%%----------------------------------------------------
%  转盘
%% @author 刘锋林
%%----------------------------------------------------

-define(m_holiday_dial, 1).             %% 玩家活动转盘数据版本号
-define(m_dial, 2).                     %% 玩家数据版本号
-define(dial_type_1, 1).                %% 幸运探宝
-define(dial_type_2, 2).                %% 高级探宝
-define(dial_type_3, 3).                %% 豪华探宝
-define(dial_max_log, 20).              %% 日志上限
-define(holiday_dial_max_log, 20).      %% 日志上限

-define(holiday_dail, 93022).          %% 转盘活动id

%% 玩家活动数据
-record(m_dial, {
    %% 版本
    ver = ?m_dial           :: non_neg_integer()
    %% 寻宝数据 [#dial_info{}]
    ,info = []
    %% 幸运值重置时间
    ,reset_time = 0
}).

%% 玩家活动数据
-record(m_holiday_dial, {
    %% 版本
    ver = ?m_holiday_dial           :: non_neg_integer()
    %% 活动camp_id
    ,camp_id = 0
    %% 积分奖励
    ,award_list = []
    %% 积分数量
    ,num = 0
    %% 总参与次数
    ,count = 0
    %% 中奖数据
    ,list = []
    %% 日志
    ,logs = []
    %% 活动开启时等级
    ,lev = 0

    %% 上期活动数据
    ,old_data = []
}).

-record(dial_info, {
    %% 寻宝类型
    type = 0
    %% 总召唤次数
    ,count = 0
    %% 幸运值
    ,lucky = 0
    %% 幸运奖励
    ,lucky_award = []
    %% 奖励ID 抽中情况 [{奖励组id, 上次抽中是第几次召唤}|...]
    ,list = []
    %% 奖励获取列表
    ,award_list = []
    %% 每日奖励获取列表
    ,day_award_list = []
    %% 首抽奖励是否领取
    ,frist_type = 0
    %% 免费刷新时间戳
    ,end_time = 0
    %% 转盘道具
    ,rand_lists = []
    %% 位置刷新抽中次数统计
    ,pos_limit_count = []
    %% 道具刷新抽中次数统计
    ,item_limit_count = []
}).

%% 抽奖数据
-record(rand_data, {
    rand_id = 0
    %% 奖励id
    ,id = 0     :: non_neg_integer()
    %% 奖励名称
    ,name = <<>>    :: bitstring()
    %% 道具bid
    ,item_id = 0        :: non_neg_integer()
    %% 道具数量
    ,item_num = 0       :: non_neg_integer()
    %% 是否珍稀物品
    ,rare = 0
    %% 概率
    ,pro = 0            :: non_neg_integer()
    %% 等级限制
    ,limit_lev = 0      :: non_neg_integer()
    %% M次以内必不出
    ,not_hit_in_m = 0   :: non_neg_integer()
    %% 是否传闻
    ,notice = 0         :: non_neg_integer()
    %% 每天最多奖励次数
    ,limit_count = 0             ::non_neg_integer()
    %% 活动最多获得数量
    ,max_count = 0             ::non_neg_integer()
}).

%% 抽奖数据
-record(holiday_dial_rand_data, {
    %% 组id
    zid = 0
    %% 奖励id
    ,id = 110
    %% 奖励名
    ,name = <<>>
    %% 奖励类型
    ,award_type = 0
    %% 道具id
    ,item_id = 0
    %% 道具数量
    ,item_num = 0
    %% 奖次比例
    ,gold_rate = 0
    %% 权重
    ,pro = 0
    %% 等级下限
    ,limit_lev_min = 0
    %% 等级上限
    ,limit_lev_max = 9999
    %% M次以内必不出
    ,not_hit_in_m = 0
    %% 抽中后M次以内必不出
    ,not_hit_in_m_after = 0
    %% L次不出后下次必出
    ,hit_when_m_after = 0
    %% 是否传闻
    ,notice = 0
    %% 大奖标记
    ,notice_rank = 0
    %% 个人奖励最大次数
    ,limit_count = 0
}).
