%%----------------------------------------------------
%  帮会任务、活跃信息
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(GUILD_QUEST_VER, 1).

%% 角色数据信息
-record(m_guild_quest, {
    ver = ?GUILD_QUEST_VER
    ,lev = 0                :: non_neg_integer()   %% 等级等级
    ,exp = 0                :: non_neg_integer()   %% 经验
    ,day_exp = 0            :: non_neg_integer()   %% 今日经验
    ,week_exp = 0           :: non_neg_integer()   %% 本周经验
    ,list = []              :: list()              %% 任务列表
}).

%%----------------------- 配置数据相关--------------

%% 任务数据
-record(guild_quest_data, {
    id = 0              %% 任务ID
    ,name = <<>>        %% 任务名称
    ,type = 0           %% 任务类型(1:日常 2:周日常)
    ,exp = 0            %% 经验活跃值
    ,progress = []      %% 进度
}).

%% @等级数据
-record(guild_quest_lev_data, {
    lev = 0         %% 等级
    ,exp = 0        %% 升级经验
    ,items = []     %% 升级奖励
    ,attr = []      %% 属性加成
}).
