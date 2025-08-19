%%----------------------------------------------------
%% 多轮自选不放回抽奖活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_OPTIONAL_LOTTERY_VER, 1).  %% 基础数据版本号

%% 抽奖类型
-define(holiday_optional_lottery_free, 1).               % 免费单抽
-define(holiday_optional_lottery_one, 2).                % 道具单抽
-define(holiday_optional_lottery_gold, 3).               % 折扣钻石单抽
-define(holiday_optional_lottery_original_gold, 4).      % 原价钻石单抽

%% 新回归活动
-record(m_holiday_optional_lottery, {
    ver = ?M_HOLIDAY_OPTIONAL_LOTTERY_VER
    ,camp_id = 0                 %% camp_id
    
    ,round = 0                   %% 当前轮次
    ,optional_type_id_list = []        %% 每轮自选终极奖励[{Round，type_id} | ...]
    ,optional_type_info = []     %% 自选终极奖励类型统计[{type_id，次数} | ...]
    
    ,round_draw_count = []        %% 每轮已抽奖次数[{Round，次数} | ...]
    ,draw_count = 0              %% 总抽奖次数
    ,draw_info = []              %% 已抽奖的奖励列表[{Round, [{奖励Id， 位置Pos} | ...]} | ...]
    ,draw_type_info = []         %% 抽奖类型统计[{Round, [{奖励类型Id，次数} | ...]} | ...]

    ,ext = []                    %% 杂项

}).

