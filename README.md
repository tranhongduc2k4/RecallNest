# RecallNest

RecallNest là ứng dụng ẩm thực giúp bạn khám phá công thức, lưu món yêu thích và tìm món từ nguyên liệu có sẵn. Dự án phát triển từ FoodAIApp với ứng dụng di động được xây dựng lại bằng Flutter.

## Đã triển khai

- Đăng ký, đăng nhập và đăng xuất.
- Khôi phục phiên khi mở lại ứng dụng. Token phiên được lưu bằng Flutter Secure Storage.
- Reels có bảng tin vuốt dọc, đăng video, lượt thích, bình luận và trả lời.
- Xem, đăng và chỉnh sửa công thức, đánh giá theo sao và bình luận.
- Sổ tay, quản lý bộ sưu tập và lưu công thức. Xem hồ sơ đầu bếp, sửa hồ sơ cá nhân và theo dõi.
- Gợi ý món bằng AI từ ảnh nguyên liệu hoặc danh sách nhập tay, đổi món và lưu gợi ý vào Sổ tay.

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

Khởi động FastAPI trước khi đăng ký hoặc đăng nhập. App mặc định kết nối `http://localhost:5000/api` trên web và `http://10.0.2.2:5000/api` trên Android Emulator. Dùng `--dart-define=API_BASE_URL=https://api.example.com/api` để chọn máy chủ khác.

Xem hướng dẫn cấu hình API và cơ sở dữ liệu trong [tài liệu backend](backend/README.md). Trang quản trị nằm ở `admin-web/` và dùng `npm ci` cùng `npm run dev` để khởi chạy.

Sau khi đăng nhập, chọn **Mở Reels** để vào bảng tin. Cấu hình Cloudinary trong backend để tải video lên.

Chọn **Mở công thức** sau khi đăng nhập để xem danh sách, đọc chi tiết hoặc đăng công thức. Cấu hình Cloudinary trong backend để tải ảnh công thức.

Chọn **Mở Sổ tay** để xem công thức đã tạo hoặc đã lưu và quản lý bộ sưu tập. Trong một công thức, chọn **Lưu** để thêm vào bộ sưu tập hoặc chạm vào tên đầu bếp để mở hồ sơ.

Chọn **Gợi ý món bằng AI** sau khi đăng nhập. Bạn có thể chụp hoặc chọn tối đa 5 ảnh (10 MB mỗi ảnh) hoặc nhập nguyên liệu, phân cách bằng dấu phẩy hay xuống dòng. Cấu hình `GEMINI_API_KEY` trong backend để chạy gợi ý. Luồng ảnh dùng mô hình YOLO có sẵn hoặc đường dẫn cấu hình qua `YOLO_MODEL_PATH`.

## Đóng góp

Nhóm có 5 thành viên. Mỗi commit ghi rõ tính năng hoặc thay đổi được bàn giao để cả nhóm dễ review và kiểm thử.
