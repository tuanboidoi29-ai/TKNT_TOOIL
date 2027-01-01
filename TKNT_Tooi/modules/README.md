# Modules

Mỗi chức năng phải nằm trong một file Ruby riêng, tên tiếng Việt không dấu và dùng dấu gạch dưới, ví dụ `thong_tin_he_thong.rb`, `tao_ban_le.rb`, `dan_canh.rb`. Tất cả file chức năng đặt trong thư mục `TKNT_Tooi/modules/`. Tên hiển thị trên giao diện dùng tiếng Việt có dấu.

Đăng ký công cụ bằng `TKNT::Tooi.register_tool(id:, title:, icon:, tooltip:, category:) { ... }`. Không gộp nhiều chức năng vào một file và không sửa lõi `bootstrap.rb` khi chỉ thêm một chức năng.
