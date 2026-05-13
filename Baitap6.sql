-- PHẦN A. PHÂN TÍCH & THIẾT KẾ
/*
1. INPUT
- p_patient_id      INT
- p_medicine_id     INT
- p_quantity        INT
- p_discount_code   VARCHAR(50)

2. OUTPUT
- p_message         VARCHAR(255)

=> Sử dụng OUT parameter cho p_message vì procedure cần
   trả thông báo trạng thái cho Backend.

3. BIẾN CỤC BỘ
- v_price           DECIMAL(18,2)
- v_stock           INT
- v_total_amount    DECIMAL(18,2)
- v_final_amount    DECIMAL(18,2)

4. LUỒNG XỬ LÝ
- Lấy price và stock của thuốc.
- Kiểm tra thuốc có tồn tại hay không.
- Kiểm tra số lượng tồn kho có đủ không.
- Nếu không đủ: trả thông báo lỗi và dừng.
- Nếu đủ:
    + Trừ tồn kho.
    + Tính tổng tiền = quantity * price.
    + Nếu discount_code = 'NV-RIKKEI' => giảm 50%.
    + Cộng số tiền cuối cùng vào Patient_Invoices.total_due.
    + Trả thông báo thành công.
*/

-- PHẦN B. TẠO PROCEDURE
DROP PROCEDURE IF EXISTS ProcessPrescription;

DELIMITER //

CREATE PROCEDURE ProcessPrescription(
    IN p_patient_id INT,
    IN p_medicine_id INT,
    IN p_quantity INT,
    IN p_discount_code VARCHAR(50),
    OUT p_message VARCHAR(255)
)
BEGIN
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_stock INT;
    DECLARE v_total_amount DECIMAL(18,2);
    DECLARE v_final_amount DECIMAL(18,2);

    -- Lấy giá và tồn kho
    SELECT price, stock
    INTO v_price, v_stock
    FROM Medicines
    WHERE medicine_id = p_medicine_id;

    -- Thuốc không tồn tại
    IF v_price IS NULL THEN
        SET p_message = 'Thất bại: Thuốc không tồn tại';

    -- Số lượng không hợp lệ
    ELSEIF p_quantity <= 0 THEN
        SET p_message = 'Thất bại: Số lượng không hợp lệ';

    -- Không đủ hàng
    ELSEIF v_stock < p_quantity THEN
        SET p_message = 'Thất bại: Kho không đủ thuốc';

    ELSE
        START TRANSACTION;

        -- Trừ kho
        UPDATE Medicines
        SET stock = stock - p_quantity
        WHERE medicine_id = p_medicine_id;

        -- Tính tiền gốc
        SET v_total_amount = p_quantity * v_price;

        -- Áp dụng mã giảm giá
        IF p_discount_code = 'NV-RIKKEI' THEN
            SET v_final_amount = v_total_amount * 0.5;
        ELSE
            SET v_final_amount = v_total_amount;
        END IF;

        -- Cộng vào công nợ
        UPDATE Patient_Invoices
        SET total_due = total_due + v_final_amount,
            last_updated = CURRENT_TIMESTAMP
        WHERE patient_id = p_patient_id;

        COMMIT;

        SET p_message = 'Thành công: Đã xử lý đơn thuốc';
    END IF;
END //

DELIMITER ;

-- PHẦN C. KIỂM THỬ
-- 1. Kê đơn bình thường (2 viên Amoxicillin, không giảm giá)
CALL ProcessPrescription(1, 1, 2, NULL, @msg);
SELECT @msg AS message;

-- 2. Kê đơn có mã NV-RIKKEI (4 viên Panadol, giảm 50%)
CALL ProcessPrescription(2, 2, 4, 'NV-RIKKEI', @msg);
SELECT @msg AS message;

-- 3. Kê đơn vượt quá tồn kho (Panadol chỉ còn tối đa 1 viên sau test trên)
CALL ProcessPrescription(3, 2, 10, NULL, @msg);
SELECT @msg AS message;

-- KIỂM TRA DỮ LIỆU SAU TEST
SELECT * FROM Medicines;
SELECT * FROM Patient_Invoices;