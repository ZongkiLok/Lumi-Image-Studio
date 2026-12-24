package main

import (
	"encoding/json"
	"fmt"
	"github.com/danieljoos/wincred"
	"github.com/lxn/walk"
	. "github.com/lxn/walk/declarative"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

const target = "LumiImageStudio.API"

func main() {
	var win *walk.MainWindow
	var address, key *walk.LineEdit
	var prompt *walk.TextEdit
	var model, size, quality *walk.ComboBox
	var preview *walk.ImageView
	var status, count *walk.Label
	var panel *walk.Composite
	var refs []string
	var saved Config
	home, _ := os.UserHomeDir()
	folder := filepath.Join(home, "Pictures", "Lumi Image Studio")
	config := func() Config {
		c := Config{strings.TrimRight(strings.TrimSpace(address.Text()), "/"), strings.TrimSpace(key.Text()), strings.TrimSpace(model.Text())}
		if c.Key == "" && c.Address == saved.Address {
			c.Key = saved.Key
		}
		return c
	}
	work := func(task func() (func(), error)) {
		panel.SetEnabled(false)
		status.SetText("正在请求…")
		go func() {
			done, err := task()
			win.Synchronize(func() {
				panel.SetEnabled(true)
				if err != nil {
					status.SetText("请求失败")
					walk.MsgBox(win, "Lumi", err.Error(), walk.MsgBoxIconError)
					return
				}
				done()
			})
		}()
	}
	save := func() {
		c := config()
		if err := c.valid(); err != nil {
			status.SetText(err.Error())
			return
		}
		cr := wincred.NewGenericCredential(target)
		cr.CredentialBlob, _ = json.Marshal(c)
		if err := cr.Write(); err != nil {
			status.SetText("保存失败，请检查凭据管理器")
			return
		}
		saved = c
		key.SetText("")
		status.SetText("已保存至 Windows 凭据管理器")
	}
	refresh := func() {
		c := config()
		work(func() (func(), error) {
			ids, e := c.models()
			return func() { model.SetModel(ids); model.SetCurrentIndex(0); status.SetText("请选择图像模型") }, e
		})
	}
	pick := func() {
		d := walk.FileDialog{Filter: "PNG / JPEG|*.png;*.jpg;*.jpeg"}
		if ok, e := d.ShowOpenMultiple(win); ok && e == nil {
			if len(d.FilePaths) > 8 {
				status.SetText("最多选择 8 张")
				return
			}
			refs = d.FilePaths
			count.SetText(fmt.Sprintf("%d / 8", len(refs)))
			count.SetToolTipText(strings.Join(refs, "\n"))
		}
	}
	generate := func() {
		c := config()
		p := strings.TrimSpace(prompt.Text())
		sz := size.Text()
		q := quality.Text()
		work(func() (func(), error) {
			path, e := c.generate(p, sz, q, refs, folder)
			return func() {
				status.SetText("已保存至图片文件夹")
				img, err := walk.NewImageFromFile(path)
				if err != nil {
					status.SetText("已保存，预览不可用")
					return
				}
				old := preview.Image()
				preview.SetImage(img)
				if old != nil {
					old.Dispose()
				}
			}, e
		})
	}
	presets := []string{"自动", "1024x1024 · 1K", "2048x2048 · 2K", "1920x1080 · FHD", "2560x1440 · QHD", "3840x2160 · 4K", "1920x1200 · 16:10", "2560x1600 · 16:10", "1536x1024 · 3:2", "1024x1536 · 2:3", "1080x1920 · 9:16"}
	ui := MainWindow{AssignTo: &win, Title: "Lumi Image Studio", MinSize: Size{Width: 820, Height: 670}, Size: Size{Width: 1080, Height: 760}, Layout: HBox{}, Children: []Widget{
		Composite{AssignTo: &panel, MaxSize: Size{Width: 370}, MinSize: Size{Width: 320}, Layout: VBox{}, Children: []Widget{
			Label{Text: "Lumi   /   API 设置", Font: Font{PointSize: 15, Bold: true}},
			Label{Text: "HTTPS Base URL（包含版本路径）"},
			LineEdit{AssignTo: &address, OnTextChanged: func() {
				if key != nil {
					key.SetText("")
				}
			}},
			Label{Text: "API Key（保存后留空即可复用）"}, LineEdit{AssignTo: &key, PasswordMode: true},
			Label{Text: "模型 ID · 可手动输入"}, ComboBox{AssignTo: &model, Editable: true},
			Composite{Layout: HBox{}, Children: []Widget{PushButton{Text: "获取模型", OnClicked: refresh}, PushButton{Text: "保存配置", OnClicked: save}}},
			Label{Text: "提示词"}, TextEdit{AssignTo: &prompt, VScroll: true, MinSize: Size{Height: 75}},
			Composite{Layout: HBox{}, Children: []Widget{PushButton{Text: "选择参考图", OnClicked: pick}, Label{AssignTo: &count, Text: "0 / 8"}, PushButton{Text: "清空", OnClicked: func() { refs = nil; count.SetText("0 / 8"); count.SetToolTipText("") }}}},
			Label{Text: "尺寸 · 可输入宽x高"}, ComboBox{AssignTo: &size, Editable: true, Model: presets, CurrentIndex: 0},
			Label{Text: "品质"}, ComboBox{AssignTo: &quality, Model: []string{"high", "medium", "low"}, CurrentIndex: 0},
			PushButton{Text: "生成图片", MinSize: Size{Height: 38}, OnClicked: generate},
		}},
		Composite{Layout: VBox{}, StretchFactor: 2, Children: []Widget{
			Label{Text: "预览", Font: Font{PointSize: 13, Bold: true}},
			ImageView{AssignTo: &preview, Mode: ImageViewModeZoom, StretchFactor: 1},
			Label{AssignTo: &status, Text: "请填写自己的 API 配置"},
			PushButton{Text: "打开图片文件夹", OnClicked: func() {
				if os.MkdirAll(folder, 0700) == nil {
					exec.Command("explorer.exe", folder).Start()
				}
			}},
		}},
	}}
	if err := ui.Create(); err != nil {
		walk.MsgBox(nil, "Lumi", err.Error(), walk.MsgBoxIconError)
		return
	}
	if cr, err := wincred.GetGenericCredential(target); err == nil && json.Unmarshal(cr.CredentialBlob, &saved) == nil {
		address.SetText(saved.Address)
		model.SetText(saved.Model)
		status.SetText("已读取本机配置")
	}
	win.Run()
}
