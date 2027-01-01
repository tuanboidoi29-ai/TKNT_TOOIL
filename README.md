# TKNT_Tooi

Khung extension SketchUp TKNT_Tooi.

## Cai dat va phat trien
- Extension entrypoint: `TKNT_Tooi.rb`
- Bootstrap co dinh: `TKNT_Tooi/bootstrap.rb`
- Giao dien HTML: `TKNT_Tooi/ui/index.html`
- Module chuc nang: `TKNT_Tooi/modules/`
- Icon: `TKNT_Tooi/icons/`
- Manifest cap nhat: `updates/manifest.json`

Bootstrap va entrypoint la phan loi co dinh; cap nhat module chi duoc phep thay doi file Ruby trong modules. Moi module trong manifest phai co URL raw.githubusercontent.com thuoc repo nay va SHA-256 trung khop.

Hot reload chi nap lai cac module Ruby da cap nhat. Cac module phai tu quan ly callback/observer va khong dang ky lap; mot so thay doi co the can khoi dong lai SketchUp.
