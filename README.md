# TKNT_Tooi

Extension SketchUp: TKNT_Tooi.

## Cau truc
- `TKNT_Tooi.rb`: dang ky SketchUpExtension.
- `TKNT_Tooi/bootstrap.rb`: loi co dinh, toolbar, HTML Dialog, bo nap module va updater.
- `TKNT_Tooi/ui/index.html`: giao dien chinh.
- `TKNT_Tooi/modules/`: moi chuc nang la mot file Ruby rieng.
- `TKNT_Tooi/icons/`: icon PNG rieng.
- `updates/manifest.json`: danh sach module va SHA-256.

## Them chuc nang
Module dang ky qua `TKNT::Tooi.register_tool(id:, title:, icon:, tooltip:, category:) { ... }`.
Manifest chi nhan URL raw thuoc repository nay va kiem tra SHA-256 truoc khi thay file.
Bootstrap khong tu cap nhat tu manifest module.

## Build
GitHub Actions kiem tra cu phap Ruby, tao RBZ va tinh SHA-256. Tai artifact tai tab Actions.
