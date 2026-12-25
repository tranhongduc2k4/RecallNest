# RecallNest

RecallNest là ứng dụng ẩm thực giúp bạn khám phá công thức, lưu món yêu thích và tìm món từ nguyên liệu có sẵn. Dự án phát triển từ FoodAIApp với ứng dụng di động được xây dựng lại bằng Flutter.

## Đã triển khai

- Đăng ký, đăng nhập và đăng xuất.
- Khôi phục phiên khi mở lại ứng dụng. Token phiên được lưu bằng Flutter Secure Storage.
- Reels có bảng tin vuốt dọc, đăng video, lượt thích, bình luận và trả lời.
- Xem, đăng và chỉnh sửa công thức, đánh giá theo sao và bình luận.
- Sổ tay, quản lý bộ sưu tập và lưu công thức. Xem hồ sơ đầu bếp, sửa hồ sơ cá nhân và theo dõi.
- Gợi ý món bằng AI từ ảnh nguyên liệu hoặc danh sách nhập tay, đổi món và lưu gợi ý vào Sổ tay.
- Khám phá công thức thịnh hành và đầu bếp nổi bật, lọc theo thẻ, xem bảng tin đang theo dõi và tìm kiếm.
- Hộp thông báo có trạng thái đọc, cài đặt nhận thông báo và liên kết đến công thức, Reels, hồ sơ đầu bếp.
- Reels mở được hồ sơ tác giả và công thức đính kèm.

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

## Chạy API cục bộ

Cài Docker Desktop và chạy các lệnh sau từ thư mục dự án. Điền `SECRET_KEY` cùng cấu hình cần thiết trong `backend/.env` trước khi khởi động API.

```powershell
Set-Location backend
Copy-Item .env.example .env
docker compose up -d db
docker compose --profile tools run --rm flyway
docker compose up -d api
```

Docker Compose dùng project `recallnest` với cơ sở dữ liệu riêng. Docker ánh xạ API ra cổng `5000`. Nếu máy đã dùng cổng này, đặt `API_HOST_PORT=5001` trong `backend/.env` và trỏ Flutter cùng trang quản trị tới cổng đó. Nếu máy đã chạy PostgreSQL ở cổng `5432`, đặt `POSTGRES_HOST_PORT=5433`. Gemini cần `GEMINI_API_KEY`. Tải ảnh công thức, ảnh đại diện và video cần thông tin Cloudinary. Đồng bộ video Pexels cần `PEXELS_API_KEY`.

## Chạy ứng dụng Flutter

```powershell
flutter pub get
flutter run -d chrome --web-port=8081
```

Khởi động FastAPI trước khi đăng ký hoặc đăng nhập. App mặc định kết nối `http://localhost:5000/api` trên web và `http://10.0.2.2:5000/api` trên Android Emulator. Dùng `--dart-define=API_BASE_URL=https://api.example.com/api` để chọn máy chủ khác.

Xem hướng dẫn cấu hình API và cơ sở dữ liệu trong [tài liệu backend](backend/README.md). Trang quản trị nằm ở `admin-web/` và dùng `npm ci` cùng `npm run dev` để khởi chạy.

Mở thẻ **Reels** trên thanh điều hướng để vào bảng tin. Cấu hình Cloudinary trong backend để tải video lên.

Trong **Khám phá**, chạm vào ảnh món để mở bảng tin tại món đó, rồi chạm tên món để xem chi tiết. Bấm **+** để đăng công thức mới. Cấu hình Cloudinary trong backend để tải ảnh công thức.

Mở thẻ **Sổ tay** để xem công thức đã tạo hoặc đã lưu và quản lý bộ sưu tập. Trong **Đã lưu**, chọn **Chọn món** để bỏ lưu nhiều công thức một lần. Xóa một bộ sưu tập giữ các món của nó trong Sổ tay. Nếu nâng cấp một cơ sở dữ liệu RecallNest đã có, áp dụng migration `V4__notebook_saved_recipes.sql` trước khi bật phiên bản API mới.

Trong **Khám phá**, chọn **Hôm nay nấu gì?** để mở gợi ý món bằng AI. Bạn có thể chụp hoặc chọn tối đa 5 ảnh (10 MB mỗi ảnh) hoặc nhập nguyên liệu, phân cách bằng dấu phẩy hay xuống dòng. Cấu hình `GEMINI_API_KEY` trong backend để chạy gợi ý. Luồng ảnh dùng mô hình YOLO đi kèm hoặc model cục bộ như `best.pt` của FoodAIApp qua biến `YOLO_MODEL_PATH`. Với Docker, đường dẫn phải đọc được từ bên trong container. Thứ tự model Gemini lấy từ `GEMINI_MODELS` trong cấu hình mẫu.

Trong **Khám phá**, chuyển sang **Đang theo dõi** để xem công thức từ những đầu bếp bạn theo dõi. Thanh tìm kiếm hỗ trợ tìm món theo tên hoặc nguyên liệu và tìm đầu bếp theo tên hoặc username.

Trong **Khám phá**, bấm chuông **Thông báo** để đọc, đánh dấu hoặc xóa thông báo. Cài đặt thông báo cũng có trong thẻ **Tài khoản**. API mới xác thực WebSocket thông báo bằng phiên đăng nhập. Dùng `WS_BASE_URL` khi dịch vụ WebSocket chạy ở địa chỉ khác API.

Khi đăng Reels, chọn **Gắn công thức** để người xem mở món từ video. Chạm vào tên tác giả trên video để xem hồ sơ. Đặt `--dart-define=APP_BASE_URL=https://app.example.com` cho bản di động để liên kết chia sẻ công thức hoặc Reels mở trong bản web đã triển khai.

## Đóng góp

Nhóm review và tích hợp theo thứ tự dưới đây. Mỗi thành viên tự tạo commit cho phần mình phụ trách.

| Thứ tự | Thành viên | Phạm vi và tệp phụ trách |
| --- | --- | --- |
| 1 | `tranhongduc2k4` | Nền Flutter, xác thực và phiên hết hạn trong `lib/api.dart`, `lib/main.dart`, `test/auth_test.dart`. Điều phối migration và tích hợp. |
| 2 | `LongDepTrai144` | Công thức và AI trong `lib/recipes.dart`, `test/recipe_test.dart`, `backend/app/modules/ai/`, `backend/app/integrations/gemini.py`, `backend/app/integrations/yolo.py`, `backend/app/core/config.py`, `backend/.env.example` và test AI. |
| 3 | `trinhdanhthi161-coder` | Sổ tay, bộ sưu tập và hồ sơ trong `lib/library.dart`, `test/library_test.dart`, `backend/app/modules/collections/`, migration V4 và phần truy vấn trạng thái lưu trong `backend/app/modules/recipes/repositories/summary_repository.py`. |
| 4 | `letantai281005` | Lưới Khám phá, bảng tin và tìm kiếm trong `lib/explore.dart`, `test/explore_test.dart`, phần Khám phá của `test/widget_test.dart` và hunk `get_explore_grid` trong `backend/app/modules/recipes/services/catalog_service.py`. |
| 5 | `trananhtrungtbd-svg` | Reels và Thông báo trong `lib/reels.dart`, `test/reels_test.dart`, `test/notifications_test.dart`, `backend/app/modules/reels/service.py` và hunk `NotificationsPage.visit` ở cuối `lib/library.dart`. |

Dùng `git add -p -- <tệp>` cho các tệp dùng chung. Trong `lib/explore.dart`, phần xử lý tác vụ khi phiên hết hạn thuộc thay đổi xác thực trước đó và phần lưới, bảng tin thuộc Khám phá. Trong `lib/library.dart`, `NotebookPage` và `ProfilePage` thuộc Sổ tay và Hồ sơ, còn `NotificationsPage.visit` thuộc Thông báo. Hàm `openRecipeComments` trong `lib/recipes.dart` tích hợp cùng Công thức trước Khám phá và Thông báo. Các thay đổi `RecipeGrid` và `avatar` trong `lib/ui.dart` đi cùng Sổ tay và Hồ sơ. Hunk kiểm thử giữ món sau khi xóa bộ sưu tập trong `backend/tests/integration/test_recipe_use_cases.py` đi cùng migration V4. Kiểm tra phần đã chọn bằng `git diff --cached` trước khi commit.

Trong đợt chỉnh giao diện, `tranhongduc2k4` phụ trách màu sắc, đăng nhập và thanh điều hướng. `LongDepTrai144` phụ trách bố cục công thức và luồng AI. `trinhdanhthi161-coder` phụ trách Sổ tay và hồ sơ. `letantai281005` phụ trách thanh tìm kiếm, khối gợi ý món và bố cục Khám phá. `trananhtrungtbd-svg` phụ trách các nút đè lên video, bảng đăng Reels và điều hướng thông báo. Màu dùng chung, kiểu thẻ và avatar nằm trong `lib/ui.dart`.
