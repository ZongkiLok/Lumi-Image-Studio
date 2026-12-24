package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"image"
	_ "image/jpeg"
	"image/png"
	"io"
	"mime/multipart"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

type Config struct{ Address, Key, Model string }

var client = &http.Client{Timeout: 6 * time.Minute, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}

func (c Config) valid() error {
	u, e := url.Parse(c.Address)
	if e != nil || u.Scheme != "https" || u.Hostname() == "" || u.User != nil || u.RawQuery != "" || u.Fragment != "" || c.Key == "" {
		return errors.New("请填写 HTTPS API 地址及密钥")
	}
	return nil
}
func fetch(address, key, typ string, body io.Reader) ([]byte, error) {
	method := "GET"
	if body != nil {
		method = "POST"
	}
	r, e := http.NewRequest(method, address, body)
	if e != nil || r.URL.Scheme != "https" {
		return nil, errors.New("地址无效")
	}
	if key != "" {
		r.Header.Set("Authorization", "Bearer "+key)
	}
	if typ != "" {
		r.Header.Set("Content-Type", typ)
	}
	response, e := client.Do(r)
	if e != nil {
		return nil, errors.New("连接失败，请检查地址和网络")
	}
	defer response.Body.Close()
	if response.StatusCode/100 != 2 {
		return nil, fmt.Errorf("HTTP %d，请检查 API 配置和模型权限", response.StatusCode)
	}
	return io.ReadAll(io.LimitReader(response.Body, 100<<20))
}
func (c Config) models() ([]string, error) {
	if e := c.valid(); e != nil {
		return nil, e
	}
	b, e := fetch(c.Address+"/models", c.Key, "", nil)
	if e != nil {
		return nil, e
	}
	var res struct{ Data []struct{ ID string } }
	if json.Unmarshal(b, &res) != nil || len(res.Data) == 0 {
		return nil, errors.New("无法读取模型，请手动输入 ID")
	}
	ids := []string{}
	for _, m := range res.Data {
		if m.ID != "" {
			ids = append(ids, m.ID)
		}
	}
	sort.Strings(ids)
	return ids, nil
}
func dimensions(s string) (string, error) {
	if s == "自动" {
		return "auto", nil
	}
	s = strings.ReplaceAll(strings.Split(strings.TrimSpace(s), " · ")[0], "×", "x")
	if regexp.MustCompile("^[1-9][0-9]{1,3}x[1-9][0-9]{1,3}$").MatchString(s) {
		a := strings.Split(s, "x")
		w, _ := strconv.Atoi(a[0])
		h, _ := strconv.Atoi(a[1])
		if w >= 64 && w <= 4096 && h >= 64 && h <= 4096 {
			return s, nil
		}
	}
	return "", errors.New("尺寸示例 1024x1024，每边 64 到 4096 像素")
}
func (c Config) generate(prompt, size, quality string, refs []string, folder string) (string, error) {
	if e := c.valid(); e != nil {
		return "", e
	}
	if prompt == "" || c.Model == "" {
		return "", errors.New("请填写提示词和模型 ID")
	}
	size, e := dimensions(size)
	if e != nil {
		return "", e
	}
	fields := map[string]string{"prompt": prompt, "size": size, "quality": quality, "model": c.Model}
	path, typ := "/images/generations", "application/json"
	var buf bytes.Buffer
	if len(refs) == 0 {
		if e = json.NewEncoder(&buf).Encode(fields); e != nil {
			return "", e
		}
	} else {
		path = "/images/edits"
		w := multipart.NewWriter(&buf)
		typ = w.FormDataContentType()
		for k, v := range fields {
			w.WriteField(k, v)
		}
		field := "image"
		if len(refs) > 1 {
			field = "image[]"
		}
		for i, p := range refs {
			file, e := os.Open(p)
			if e != nil {
				return "", e
			}
			data, e := io.ReadAll(io.LimitReader(file, 30000000))
			file.Close()
			if e != nil || len(data) >= 30000000 {
				return "", errors.New("每张图片须小于 30 MB")
			}
			mime := http.DetectContentType(data)
			ext := ".png"
			if mime == "image/jpeg" {
				ext = ".jpg"
			} else if mime != "image/png" {
				return "", errors.New("请选择 PNG 或 JPEG")
			}
			part, e := w.CreatePart(map[string][]string{"Content-Disposition": {fmt.Sprintf("form-data; name=%q; filename=\"ref%d%s\"", field, i, ext)}, "Content-Type": {mime}})
			if e != nil {
				return "", e
			}
			part.Write(data)
		}
		w.Close()
	}
	b, e := fetch(c.Address+path, c.Key, typ, &buf)
	if e != nil {
		return "", e
	}
	var res struct {
		Data []struct {
			B64 string `json:"b64_json"`
			URL string
		}
	}
	if json.Unmarshal(b, &res) != nil || len(res.Data) == 0 {
		return "", errors.New("未收到图片")
	}
	x := res.Data[0]
	if x.B64 != "" {
		b, e = base64.StdEncoding.DecodeString(x.B64)
	} else {
		b, e = fetch(x.URL, "", "", nil)
	}
	if e != nil {
		return "", e
	}
	img, _, e := image.Decode(bytes.NewReader(b))
	if e != nil {
		return "", errors.New("仅支持 PNG 或 JPEG 回图")
	}
	if e = os.MkdirAll(folder, 0700); e != nil {
		return "", e
	}
	f, e := os.CreateTemp(folder, "Lumi-*.png")
	if e != nil {
		return "", e
	}
	e = png.Encode(f, img)
	ce := f.Close()
	if e != nil || ce != nil {
		os.Remove(f.Name())
		return "", errors.New("保存失败")
	}
	return filepath.Clean(f.Name()), nil
}
