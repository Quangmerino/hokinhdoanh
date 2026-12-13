# Rà soát Sổ Tay Hộ Kinh Doanh

## Quyết định về nền tảng

Giữ Flutter cho Android, iOS và web ở giai đoạn hiện tại. Đây là ứng dụng nghiệp vụ có nhiều màn hình tương tác và tích hợp dùng chung như quét mã, vị trí, xuất CSV và quản lý phiên. Bản native đã có cấu hình build. Chuyển framework sẽ tạo thêm một frontend phải duy trì và kiểm tra lại quy tắc bán hàng, nhập kho, trả vỏ, ghi nợ và phân quyền.

Cài PWA phụ thuộc vào HTTPS, manifest và khả năng của trình duyệt. React, Vue và Flutter đều có thể dùng manifest. Service worker là một phần riêng để quản lý tải lại và offline. Flutter hiện giao việc quản lý service worker lưu cache cho ứng dụng. [MDN về khả năng cài PWA](https://developer.mozilla.org/en-US/docs/Web/Progressive_web_apps/Guides/Making_PWAs_installable) · [Flutter Web FAQ](https://docs.flutter.dev/platform-integration/web/faq)

| Phương án | Khi nào phù hợp | Chi phí với dự án |
| --- | --- | --- |
| Flutter hiện tại | Duy trì Android, iOS và PWA cùng lúc | Tối ưu theo số đo thực tế, giữ lại các luồng nghiệp vụ hiện có |
| React + TypeScript + Vite | Ưu tiên web và đội ngũ đã vận hành React | Viết lại giao diện và tích hợp web, kiểm thử tương đương với Flutter |
| Vue 3 + TypeScript + Vite | Ưu tiên web và đội ngũ đã vận hành Vue | Phạm vi chuyển đổi tương tự React. Chọn theo kinh nghiệm đội ngũ và kết quả prototype |

Vite PWA có tích hợp cho cả React và Vue. Quyết định chuyển nên dựa vào một prototype POS có cùng dữ liệu, cùng kiểm tra nghiệp vụ và kết quả đo trên thiết bị người dùng. [Vite Plugin PWA](https://vite-pwa-org.netlify.app/frameworks/)

Bản web release đo tại máy có `main.dart.js` khoảng 3,37 MB, tương đương 0,98 MB khi nén gzip riêng tệp này. Gói build còn có các biến thể CanvasKit cho trình duyệt. Đây là kích thước tệp, cần đo tải thực tế theo trình duyệt và cấu hình hosting trước khi so với React hoặc Vue.

## Phạm vi và phát hiện

Rà soát ứng dụng Flutter, các module nghiệp vụ, lớp API và lưu trữ, cấu hình web, CI web/mobile và bộ test trong repo này. Hợp đồng API được đọc từ client. Kiểm chứng phân quyền, bảo mật xác thực và tính nhất quán giao dịch phía máy chủ cần repo backend hoặc môi trường kiểm thử.

| Mảng | Phát hiện và ưu tiên |
| --- | --- |
| Đăng nhập, phục hồi và phân quyền | Nhánh phục hồi hiện hỗ trợ mã mô phỏng trong phản hồi. Xác minh môi trường production chỉ phát mã qua kênh xác thực. Kiểm tra quyền chủ hộ và nhân viên ở API. Rà soát cách lưu phiên theo nền tảng. |
| Danh mục và kho | Tìm kiếm đang dựa trên dữ liệu đã tải về với giới hạn 200 mặt hàng. Kiểm thử cửa hàng lớn và thêm phân trang hoặc tìm kiếm phía API. Tách vị trí khỏi luồng vào ứng dụng. |
| Bán hàng và nhập kho | Checkout gửi máy chủ xử lý đơn, sau đó tải lại nhiều nhóm dữ liệu. Xác minh khóa chống ghi trùng khi gửi lại sau timeout và giao dịch nguyên tử giữa đơn, kho, quỹ, công nợ. |
| Sổ nợ và VietQR | Giữ tách biệt số tiền mở trong VietQR, số tiền người dùng xác nhận đã thu và số dư API. Đối chiếu trường hợp thu một phần, hủy đơn, khách lẻ chuyển sang khách ghi nợ và trả vỏ. |
| Dòng tiền và CSV | Báo cáo tổng hợp từ các bản ghi client tải về và lọc theo kỳ. Giới hạn 200 đơn và 200 giao dịch có thể làm thiếu số liệu. Ưu tiên báo cáo tổng hợp và xuất theo kỳ từ API, đối chiếu với sổ quỹ máy chủ. |
| Lưu trữ, đồng bộ và hiệu năng | SQLite dự phòng được bỏ qua trên web. Tách dữ liệu theo màn hình và đo khởi động trước khi thay framework. Muốn bán khi offline cần hàng đợi giao dịch, khóa chống trùng, xử lý xung đột tồn kho và trạng thái xác nhận rõ ràng. |
| PWA và phát hành | Web đang dùng đường dẫn con trên GitHub Pages. Cần kiểm tra cài trên Safari iOS và Chrome Android, bao gồm mở lại từ biểu tượng, chế độ ngang, quyền camera và quy trình nâng phiên bản. Đồng bộ phiên bản Flutter dùng trong CI và môi trường phát triển. Điều kiện ký Android hiện tham chiếu trực tiếp vào `secrets` trong `if`. Đưa biến điều kiện vào môi trường của job theo cú pháp được hỗ trợ. [Tài liệu GitHub Actions](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets#using-secrets-in-a-workflow) |
| Hỗ trợ | Phiếu hiện được sao chép để chuyển cho quản trị viên. Cân nhắc tạo phiếu phía máy chủ nếu cần theo dõi người xử lý và tiến độ. |

## Thứ tự thực hiện

1. Kiểm tra tài khoản, quyền API, tính đúng số liệu theo kỳ và tính toàn vẹn khi giao dịch được gửi lại.
2. Đo thời gian từ mở ứng dụng đến thao tác được trên Android tầm thấp và iPhone. Ghi dung lượng tải ban đầu, p75 khi mạng chậm, thời gian tìm hàng và số bước lưu một đơn.
3. Tối ưu theo số đo bằng cách giảm dữ liệu tải lúc khởi động, phân trang API, lưu cache tài nguyên tĩnh theo phiên bản và thêm chỉ báo dữ liệu đang tải hoặc đã cũ.
4. Nếu phần lớn người dùng chọn web và Flutter vẫn hụt mục tiêu sau tối ưu, làm prototype một luồng POS bằng React hoặc Vue theo năng lực đội ngũ. Dùng cùng kịch bản và dữ liệu để quyết định có đáng duy trì frontend thứ hai hay không.
