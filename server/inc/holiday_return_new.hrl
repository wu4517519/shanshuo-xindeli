%%----------------------------------------------------
%% 新版回归活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_RETURN_NEW_VER, 1).  %% 基础数据版本号

%% 奖励状态
-define(holiday_return_new_award_status_not, 0).         % 不可领取
-define(holiday_return_new_award_status_act, 1).              % 可领取
-define(holiday_return_new_award_status_gain, 2).             % 已领取

%% 抽奖类型
-define(holiday_return_new_draw_free, 1).               % 免费单抽
-define(holiday_return_new_draw_one, 2).                % 单抽
-define(holiday_return_new_draw_ten, 3).               % 十连抽

%% 新回归活动
-record(m_holiday_return_new, {
    ver = ?M_HOLIDAY_RETURN_NEW_VER
    ,period = 0                 %% 周期
    ,start_time = 0             %% 开启时间
    ,end_time = 0               %% 结束时间

    ,gift_status = 0            %% 回归礼包领取状态
    ,sign_list = []             %% 签到列表[{天数，签到状态} | ...]
    ,quest_list = []            %% 回归任务数据[#quest{} | ...]
    ,exchange_day_list = []     %% 每日兑换限购[{Id, 购买次数} | ...]
    ,exchange_buy_list = []     %% 活动期内兑换限购[{Id, 购买次数} | ...]

    %% 抽奖
    ,free_draw_count = 0        %% 免费抽奖次数
    ,draw_count = 0             %% 已抽奖次数
    ,draw_info = 0              %% 已抽奖的奖励列表[奖励Id | ...]
    ,draw_type_info = []        %% 抽奖类型统计[{奖励类型Id，次数} | ...]

    %% 红包
    ,must_not = []            %% 发送红包获得物品N次后必不出情况（[{物品id, 抽中次数} | ...]）
    ,get_red_count = 0        %% 今日领取红包次数
    ,red_packet_info = []     %% 红包界面显示情况[{红包id，领取状态}|...]
    ,get_red_info = []        %% 已经领取过的红包[id|...]

    ,ext = []                 %% 杂项

}).

%% 回归任务配置相关
-record(holiday_return_new_feat_data, {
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
