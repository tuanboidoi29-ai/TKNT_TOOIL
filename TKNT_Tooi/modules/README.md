# Modules

Mỗi công cụ là một file Ruby độc lập trong thư mục này. Module nên đăng ký lệnh bằng
`TKNT::Tooi.register_tool(id:, title:, icon:, tooltip:) { ... }`.
Không sửa bootstrap.rb hoặc file đăng ký extension khi cập nhật tính năng.
