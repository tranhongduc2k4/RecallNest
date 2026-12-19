# RecallNest

RecallNest là ứng dụng ẩm thực giúp bạn khám phá công thức, lưu món yêu thích và tìm món từ nguyên liệu có sẵn. Dự án phát triển từ FoodAIApp với ứng dụng di động được xây dựng lại bằng Flutter.

## Phạm vi dự án

- Khám phá công thức và tìm kiếm đầu bếp.
- Gợi ý món ăn bằng AI từ ảnh hoặc danh sách nguyên liệu.
- Lưu công thức vào Sổ tay và sắp xếp theo bộ sưu tập.
- Xem và đăng video nấu ăn ngắn trên Reels.
- Theo dõi đầu bếp, bình luận, đánh giá và nhận thông báo.

Commit khởi tạo thiết lập nền Flutter và tích hợp mã nguồn backend cùng trang quản trị từ FoodAIApp tại commit `f9c2969`. Các luồng ứng dụng Flutter được bổ sung qua các commit tiếp theo.

## Công nghệ

| Thành phần | Công nghệ |
| --- | --- |
| Ứng dụng | Flutter, Dart |
| Backend | FastAPI, Python |
| Cơ sở dữ liệu | PostgreSQL |
| Trang quản trị | React, TypeScript, Vite |

## Chạy ứng dụng Flutter

```powershell
flutter pub get
flutter run -d chrome --web-port=8081
```

Xem hướng dẫn cấu hình API và cơ sở dữ liệu trong [tài liệu backend](backend/README.md). Trang quản trị nằm ở `admin-web/` và dùng `npm ci` cùng `npm run dev` để khởi chạy.

## Đóng góp

Nhóm có 5 thành viên. Mỗi commit ghi rõ tính năng hoặc thay đổi được bàn giao để cả nhóm dễ review và kiểm thử.
