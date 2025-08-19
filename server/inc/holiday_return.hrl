%%----------------------------------------------------
%  回归活动
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_RETURN_SIGN_VER, 2).  %%回归签到版本号
-define(M_HOLIDAY_RETURN, 3).  %% 基础数据版本号
-define(M_HOLIDAY_RETURN_FEAT_VER, 1).  %% 角色回归任务版本号

%% 状态
-define(holiday_return_sign_days_status_not, 1).              % 不可领取
-define(holiday_return_sign_status_act, 2).              % 可领取
-define(holiday_return_sign_status_gain, 3).             % 已领取

-define(holiday_return_drop_hook, 75001).  %% 挂机掉落ID
-define(holiday_return_drop_pass, 75002).  %% 通关掉落ID

%% 回归签到信息
-record(m_holiday_return_sign, {
    %% 版本号
    ver = ?M_HOLIDAY_RETURN_SIGN_VER
    %% 登录状态列表
    , status_list = []
    %% 登录天数
    , login_day = 0
}
).

%% 角色无尽信息
-record(m_holiday_return, {
    ver = ?M_HOLIDAY_RETURN
    ,period = 0        %% 周期
    ,start_time = 0    %% 开启时间
    ,end_time = 0      %% 结束时间
    ,is_buy = 0        %% 特权礼包是否购买
    ,exchange_day_list = []  %% 每日兑换限购
    ,exchange_buy_list = []  %% 活动期内兑换限购
    ,return_discount_buy_list = []    %% 超值特惠购买列表
    ,bind_code = 0              %% 绑定邀请码
    ,bind_end_time = 0          %% 可绑定的结束时间
    ,bind_roleid = {0, <<>>}    %% 绑定角色
    ,reward_list = []           %% 奖励列表
    ,old_data = []              %% 老数据
    ,bind_power = 0             %% 绑定时的战力
    ,bind_charge = 0            %% 绑定时的充值
    ,partner_half = []          %% 英雄半消耗升级升星记录（用于返还材料时的计算）
}).

%% 角色回归任务信息
-record(m_holiday_return_feat, {
    ver = ?M_HOLIDAY_RETURN_FEAT_VER
    %% 回归任务数据
    ,quest_list = []     ::non_neg_integer()
    %% 周期
    ,period = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 回归任务配置相关
-record(holiday_return_feat_data, {
    %% 活动id
    period = 0         :: non_neg_integer()
    %% 任务id
    ,id = 0     ::non_neg_integer()
    %% 父任务id
    ,f_id = 0
    %% 子任务id
    ,s_id = 0
    %% 任务接取后几天重置
    ,ref_day = 0
    %% 任务需求
    ,progress = []
    %% 奖励
    ,award = []
}).
