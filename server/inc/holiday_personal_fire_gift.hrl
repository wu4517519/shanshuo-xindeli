%%----------------------------------------------------
%% 个推触发礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_PRESONAL_FIRE_GIFT_VER, 1).     %% 角色触发礼包版本号

%% 角色触发礼包
-record(m_holiday_personal_fire_gift, {
    ver = ?M_HOLIDAY_PRESONAL_FIRE_GIFT_VER
    ,gift_list = []       %% 激活的礼包列表[{id, zone_id, charge_id, buy_count, limit_count, start_time, end_time} | ...]

    ,ext = []            %% 杂项[{buy_zone_id，[zone_id | ...]}, {once_id, [id | ...]}]
}).
