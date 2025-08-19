%%----------------------------------------------------
%% 成长自选商城
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_FIRE_GIFT_VER, 1).     %% 角色触发礼包版本号
-define(FIRE_GIFT_INFO_VER, 1).     %% 礼包信息版本号

%% 限购类型
-define(fire_limit_day, 1).         %% 日限购
-define(fire_limit_week, 2).        %% 周限购
-define(fire_limit_month, 3).       %% 月限购
-define(fire_limit_all, 4).         %% 永久限购

%% 角色触发礼包
-record(m_holiday_fire_gift, {
    ver = ?M_HOLIDAY_FIRE_GIFT_VER
    ,gift_list = []       %% 已激活的礼包列表[#fire_gift_info{} | ...]

    ,old_gift_list = []      %% 已激活过的礼包列表[#fire_gift_info{} | ...]
    ,ext = []            %% 杂项
}).

%% 礼包信息
-record(fire_gift_info, {
   ver = ?FIRE_GIFT_INFO_VER
    ,id = 0         %% 礼包id
    ,charge_id = 0         %% 充值id
    ,start_time = 0         %% 激活时间
    ,end_time = 0           %% 结束时间
    ,buy_count = 0          %% 已购次数
    ,limit_count = 0        %% 限购次数
    ,is_loop = 0            %% 是否循环
    ,limit_type = 0         %% 限购类型（1：天限购，2：周限购，3：月限购，4：永久限购）
    ,ext = []               %% 杂项
}).