# Customer Order Frequency Dashboard

## Tổng quan dự án
Dự án phân tích tần suất đặt hàng của nhóm khách hàng khôi phục hoặc mở mới (mở mới là nhóm khách chưa từng mua hàng của công ty, khôi phuc là nhóm khách hàng trên 6 tháng không phát sinh đơn hàng) nhằm kiểm tra hiệu quả KPI mở mới khôi phục khách hàng của sales có thật sự hiểu quả không. 

## Công cụ sử dụng
- Metabase
- SQL

## Nội dung phân tích
- Phân nhóm khách hàng là khách khôi phục hay mở mới
- Khách hàng được khôi phục/mở mới từ thời gian nào (tháng nào, năm nào?)
- Tần suất đặt hàng (bao lâu khách mới lấy hàng 1 lần, đơn vị tính là tháng) tính từ ngày khôi phục/mở mới đến hiện tại
- Sản lượng bình quân mỗi lần lấy hàng
- Checking để kiểm tra xem sales có sự gian lận trong KPI hay không, nếu các khách mà có nhiều hơn 1 lần được tính là khôi phục thì cần xem xét lại
- 
## Cấu trúc thư mục
- `queries/` : Các câu SQL sử dụng trong Metabase
- `screenshots/` : Ảnh dashboard và biểu đồ

## Dashboard
Ảnh dashboard được lưu trong thư mục `screenshots`.

## Ghi chú
- Dữ liệu bảng đã có sẵn trong hệ thống
- Repository tập trung vào logic SQL và báo cáo phân tích

