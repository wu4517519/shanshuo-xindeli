%%----------------------------------------------------
%% 元旦充值返利
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_CHARGE_REBATE_VER, 2).     %% 元旦充值返利版本号

%% 角色触发礼包
-record(m_holiday_charge_rebate, {
    ver = ?M_HOLIDAY_CHARGE_REBATE_VER
    ,rebate_gold = 0       %% 已返利的钻石数量

    ,first_click = 0       %% 是否元旦返利期间首次点击
    ,first_point = 0       %% 是否元旦返利活动期间首次红点
    ,is_start = 0          %% 是否开启过元旦返利活动

    ,ext = []               %% 杂项
    ,camp_id = 0               %% campId
}).
