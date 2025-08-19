%%----------------------------------------------------
%% 花火大会
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_PETARD_VER, 2).     %% 花火活动版本号

%% 花火积分奖励状态
-define(holiday_petard_reward_not, 0).  %% 不可领取
-define(holiday_petard_reward_act, 1).  %% 可领取
-define(holiday_petard_reward_take, 2). %% 已领取

%% 红包领取状态
-define(holiday_red_packet_not, 0).  %% 不可领取
-define(holiday_red_packet_act, 1).  %% 可领取
-define(holiday_red_packet_take, 2). %% 已领取

-define(petard_start_time, holiday_petard_data:get_const(petard_start_time)). %% 花火大会开始时间
-define(petard_end_time, holiday_petard_data:get_const(petard_end_time)). %% 花火大会结束时间

-define(petard_meteor, holiday_petard_data:get_const(meteor_bid)). %% 流星弹Bid
-define(petard_firework, holiday_petard_data:get_const(firework_bid)). %% 礼花炮Bid

%% 花火活动信息
-record(m_holiday_petard, {
    ver = ?M_HOLIDAY_PETARD_VER
    ,camp_id = 0              %% 当前活动id
    ,end_time = 0              %% 活动结束时间
    
    ,get_red_count = 0        %% 今日领取红包次数
    ,send_red_count = 0       %% 今日发送红包次数
    ,send_notice = 0          %% 今日是否已发送参与弹窗
    ,must_not_small = []      %% 小烟花抽中N次必不出情况（[{物品id, 抽中次数} | ...]）
    ,must_not_big = []        %% 大烟花抽中N次必不出情况（[{物品id, 抽中次数} | ...]）
    ,petard_reward = []       %% 花火积分奖励[{奖励id，领取状态}|...]
    ,red_packet_info = []     %% 红包界面显示情况[{红包id，领取状态}|...]
    ,get_red_info = []        %% 已经领取过的红包[id|...]
    
}).

%% 红包
-record(petard_red_packet, {
    id = 0                       %% 红包id
    ,rid = {0, <<>>}             %% 发送角色ID
    ,name = <<>>                 %% 发送角色名
    ,face_id = 0                 %% 发送角色头像
    ,avatar_bid = 0              %% 发送角色头像框
    ,num = 0                     %% 已领人数
    ,max_num = 0                 %% 最大可领人数
    ,is_max = 0                  %% 是否达到领取上限
    ,mems = []                   %% 领取信息 [#get_red_packet_info | ...]
    ,must_not = []               %% 抽中N次必不出情况（[{物品id, 抽中次数} | ...]）
    ,start_time = 0              %% 开始时间
    ,end_time = 0                %% 超时时间
    ,msg_id = 0                  %% 红包寄语ID
}).

%% 红包领取信息（传闻信息）
-record(get_red_packet_info, {
    r_id = {0, <<>>}              %% 领取角色ID
    ,red_id = 0                  %% 红包id
    ,name = <<>>                 %% 角色名
    ,lev = 0                     %% 角色等级
    ,face_id = 0                 %% 角色头像
    ,avatar_bid = 0              %% 角色头像框
    ,time = 0                    %% 时间
    ,item = []                   %% 领取物品[{item_id, num}|...]
}).

%% 自增信息
-record(self_add_info, {
    id = 0
    ,time = 0       %% 自增检查时间（时间戳）
    ,score = 0      %% 自增分数段
    ,status = 0      %% 是否已经自增
    ,total_time = 0         %% 自增时长（小时）
    ,interval = 0         %% 自增间隔（秒）
}).
