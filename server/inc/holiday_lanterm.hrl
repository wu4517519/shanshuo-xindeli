%%----------------------------------------------------
%  元宵活动数据
%% @author liufenglin
%%----------------------------------------------------

-define(lanterm_festival, 1).  %% 版本号
-define(lanterm_adventure, 1).  %% 版本号
-define(lanterm_adventure1, 1).  %% 版本号
-define(lanterm_adventure2, 1).  %% 版本号
-define(lanterm_adventure3, 1).  %% 版本号

%% 元宵灯会相关
-record(m_lanterm_festival, {
    ver = ?lanterm_festival
    %% 当前灯会总次数 （[{奖池id, 次数}]）
    ,all_count = []     ::non_neg_integer()
    %% 当前灯会总消耗数量
    ,all_num = 0         :: non_neg_integer()
    %% 奖池内容[{奖池id, [{奖励id, 是否还能继续抽取}]}]
    ,award_list = []       :: list()
    %% 活动id
    ,camp_id = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 元宵冒险相关
-record(m_lanterm_adventure, {
    ver = ?lanterm_adventure
    %% 当前灯会总次数 （[{奖池id, 次数}]）
    ,quest_list = []     ::non_neg_integer()
    %% 活动id
    ,camp_id = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 元宵冒险1相关
-record(m_lanterm_adventure1, {
    ver = ?lanterm_adventure1
    %% 当前灯会总次数 （[{奖池id, 次数}]）
    ,quest_list = []     ::non_neg_integer()
    %% 活动id
    ,camp_id = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 元宵冒险2相关
-record(m_lanterm_adventure2, {
    ver = ?lanterm_adventure2
    %% 当前灯会总次数 （[{奖池id, 次数}]）
    ,quest_list = []     ::non_neg_integer()
    %% 活动id
    ,camp_id = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 元宵冒险3相关
-record(m_lanterm_adventure3, {
    ver = ?lanterm_adventure3
    %% 当前灯会总次数 （[{奖池id, 次数}]）
    ,quest_list = []     ::non_neg_integer()
    %% 活动id
    ,camp_id = 0         :: non_neg_integer()
    %% 额外数据
    ,extra = []
    %% 上期活动数据
    ,old_data = []         :: list()
}).

%% 元宵冒险配置相关
-record(holiday_lanterm_adventure_data, {
    %% 活动id
    camp_id = 0         :: non_neg_integer()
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

