select sub_query.business_unit_name as "BU Name",
    sub_query.user_name as "Salesman",
    sub_query.customer_code as "Mã khách hàng", 
    sub_query.customer_name as "Tên khách hàng", 
    sub_query.first_month_occurrence as "Tháng", 
    EXTRACT(YEAR FROM cast({{report_to_date}} AS timestamp)) as "Năm", 
    sub_query.customer_classify as "Phân loại",
    sub_query.from_occurrence_to_current / sub_query.total_order_in_year as "Tần suất mua hàng (tháng/lần)",
    sub_query.total_vol_current_year/ sub_query.total_order_in_year as "SLBQ",
    coalesce(khoi_phuc.count_large_gap, 0) as "Checking KH MM/KP",
    khoi_phuc.count_large_gap
from
(
    SELECT  c.id as customer_id, bu.name as business_unit_name, u.name as user_name, c.code as customer_code, p.name as customer_name, 
    -- Lấy tháng sớm nhất mà phát sinh đơn hàng cho từng khách hàng
    case 
        when MAX(restore_current_year.count_large_gap) > 0 and EXISTS (
                    SELECT 1
                    FROM core.orders o_recent 
                    WHERE o_recent.customer_id = c.id and o_recent.order_status_code in ('APPROVE', 'SOLD', 'DELIVERED')
                        AND o_recent.created_date between date_trunc('month', cast(MIN(o.created_date) AS timestamptz) - INTERVAL '6 months') and date_trunc('month', cast(MIN(o.created_date) AS timestamptz)) and o_recent.delivered_units > 0 and
                        ( 
                            o_recent.total_amount > 0 or exists 
                            (
                                select 1 
                                from core.order_items oi 
                                    JOIN core.products p ON oi.product_id = p.id
                                    JOIN core.product_categories pc ON p.product_category_id = pc.id
                                where oi.order_id = o_recent.id and pc.code in ('MK', 'SK')
                            )
                        )
                    LIMIT 1
                )
        then MAX(EXTRACT(MONTH FROM restore_current_year.latest_restore)) 
        else MIN(EXTRACT(MONTH FROM o.created_date)) end AS first_month_occurrence,
    EXTRACT(MONTH FROM cast({{report_to_date}} AS timestamp)) - MIN(EXTRACT(MONTH FROM o.created_date)) as from_occurrence_to_current,
  	CASE 
  	    WHEN 
        (
         -- KH phát sinh đơn hàng hơn 6 tháng trước
            EXISTS
              	(
                    SELECT 1
                    FROM core.orders o_recent 
                    WHERE o_recent.customer_id = c.id and o_recent.order_status_code in ('APPROVE', 'SOLD', 'DELIVERED')
                        and date_trunc('month', o_recent.created_date) < date_trunc('month', cast(MIN(o.created_date) AS timestamptz) - INTERVAL '6 months') and o_recent.delivered_units > 0 and
                        ( 
                            o_recent.total_amount > 0 or exists 
                            (
                                select 1 
                                from core.order_items oi 
                                    JOIN core.products p ON oi.product_id = p.id
                                    JOIN core.product_categories pc ON p.product_category_id = pc.id
                                where oi.order_id = o_recent.id and pc.code in ('MK', 'SK')
                            )
                        )
                    LIMIT 1
                )
            AND
            (
                -- 6 Tháng gần nhất (không tính tháng hiện tại), số đơn hàng = 0
                NOT EXISTS (
                    SELECT 1
                    FROM core.orders o_recent 
                    WHERE o_recent.customer_id = c.id and o_recent.order_status_code in ('APPROVE', 'SOLD', 'DELIVERED')
                        AND o_recent.created_date between date_trunc('month', cast(MIN(o.created_date) AS timestamptz) - INTERVAL '6 months') and date_trunc('month', cast(MIN(o.created_date) AS timestamptz)) and o_recent.delivered_units > 0 and
                        ( 
                            o_recent.total_amount > 0 or exists 
                            (
                                select 1 
                                from core.order_items oi 
                                    JOIN core.products p ON oi.product_id = p.id
                                    JOIN core.product_categories pc ON p.product_category_id = pc.id
                                where oi.order_id = o_recent.id and pc.code in ('MK', 'SK')
                            )
                        )
                    LIMIT 1
                )
                -- KH khôi phục trong năm nay
                OR
                (
                    max(restore_current_year.count_large_gap) > 0
                )
            ) 
        ) 
        THEN 'Khách khôi phục'
        WHEN 
          -- KH chưa từng phát sinh đơn hàng trước đó (không tính tháng hiện tại)
            NOT EXISTS (
                SELECT 1
                FROM core.orders o_recent 
                WHERE o_recent.customer_id = c.id and o_recent.order_status_code in ('APPROVE', 'SOLD', 'DELIVERED')
                	AND o_recent.created_date < date_trunc('month', MIN(o.created_date)) and o_recent.delivered_units > 0 and
                	( 
                        o_recent.total_amount > 0 or exists 
                        (
                            select 1 
                            from core.order_items oi 
                                JOIN core.products p ON oi.product_id = p.id
                                JOIN core.product_categories pc ON p.product_category_id = pc.id
                            where oi.order_id = o_recent.id and pc.code in ('MK', 'SK')
                        )
                    )
                LIMIT 1
            )
        THEN 'Khách mới'
        ELSE 'Inactive'
    END AS customer_classify,
    count(o.id) as total_order_in_year,
    max(vol_sub.total_vol_current_year) as total_vol_current_year
 FROM core.customers c
    JOIN core.parties p on p.id = c.party_id
  	JOIN core.customer_business_units cbu on cbu.customer_id = c.id 
  	JOIN core.business_units bu on bu.id = cbu.business_unit_id 
  	JOIN core.customer_exts ext on c.id = ext.customer_id and ext.is_internal_customer = false
  	JOIN core.users  u on u.id = c.customer_owner_id and u.status_code = 'A'
   	JOIN core.orders o ON o.order_status_code in ('APPROVE', 'SOLD', 'DELIVERED') and o.order_type_code in ('RUSH_ORDER', 'SCHEDULING_AGREEMENT', 'HOLD_ORDER') and o.customer_id = c.id
             AND o.created_date between date_trunc('year', cast({{report_to_date}} AS timestamp)) AND cast({{report_to_date}} AS timestamp) and o.delivered_units > 0 and
             ( 
                o.total_amount > 0 or exists 
                (
                    select 1 
                    from core.order_items oi 
                        JOIN core.products p ON oi.product_id = p.id
                        JOIN core.product_categories pc ON p.product_category_id = pc.id
                    where oi.order_id = o.id and pc.code in ('MK', 'SK') 
                )
            )
    -- KH khôi phục năm nay
    LEFT JOIN (
            WITH order_diff AS (
                SELECT 
                    o.id, o.customer_id, 
                    o.created_date, 
                    LAG(o.created_date) OVER (PARTITION BY o.customer_id ORDER BY o.created_date) AS prev_created_date
                FROM core.orders o
                WHERE o.order_status_code IN ('APPROVE', 'SOLD', 'DELIVERED') and o.delivered_units > 0 and o.total_amount > 0 
                    and o.created_date between date_trunc('year', cast({{report_to_date}} AS timestamp)) and cast({{report_to_date}} AS timestamp)
            )
            SELECT 
                customer_id, max(created_date) as latest_restore,
                COUNT(*) AS count_large_gap
            FROM order_diff
            WHERE prev_created_date IS NOT NULL
              AND date_trunc('month', created_date) > date_trunc('month', prev_created_date) + INTERVAL '6 months' 
            GROUP BY customer_id
        ) as restore_current_year on restore_current_year.customer_id = c.id 
    LEFT JOIN (
        SELECT 
            i.sold_to_customer_id,
            -- Volume for current month
            ROUND(SUM(CASE 
                WHEN (pc.code = 'MK' or pc.code = 'SK')
                THEN ii.units * p.convert_rate2 
                ELSE 0 
            END)::NUMERIC, 2) AS total_vol_current_year
        FROM core.invoices i
            JOIN core.invoice_items ii ON i.id = ii.invoice_id
            JOIN core.products p ON ii.product_id = p.id
            JOIN core.product_categories pc ON p.product_category_id = pc.id
        WHERE 
            -- Lấy HĐ từ đầu ngoái
            i.invoice_date > date_trunc('year', cast({{report_to_date}} AS timestamp))
            -- Invoice status
            AND i.invoice_status_code IN ('COMPLETED', 'PENDING_COMPLETE') 
            AND i.invoice_status_type = 'InvoiceStatus'
            -- Filter by TCode
            AND (i.ext_attributes ->> 'TCode') IN ('X01', 'X09', 'X13')
        GROUP BY i.sold_to_customer_id
    ) AS vol_sub ON vol_sub.sold_to_customer_id = c.id
 WHERE c.customer_status_code in ('IN_USED', 'VERIFIED') and c.code is not null
    [[AND bu.code = ANY (string_to_array({{bu}}, ','))]]
    GROUP BY u.name, c.id, c.code, p.name, bu.name, c.customer_owner_id
    -- HAVING MIN(EXTRACT(MONTH FROM o.created_date)) > 0
) as sub_query
left join (
    WITH order_diff AS (
        SELECT 
            o.id, o.customer_id, 
            o.created_date, 
            LAG(o.created_date) OVER (PARTITION BY o.customer_id ORDER BY o.created_date) AS prev_created_date
        FROM core.orders o
        WHERE o.order_status_code IN ('APPROVE', 'SOLD', 'DELIVERED') and o.created_date < date_trunc('year', cast({{report_to_date}} AS timestamp)) and o.delivered_units > 0 and o.total_amount > 0 
    )
    SELECT 
        customer_id,
        COUNT(*) AS count_large_gap
    FROM order_diff
    WHERE prev_created_date IS NOT NULL
      AND date_trunc('month', created_date) > date_trunc('month', prev_created_date) + INTERVAL '6 months'
    GROUP BY customer_id
) as khoi_phuc on khoi_phuc.customer_id = sub_query.customer_id and sub_query.customer_classify != 'Khách hàng mới'
where sub_query.customer_classify != 'Inactive' 
order by sub_query.user_name, sub_query.first_month_occurrence
