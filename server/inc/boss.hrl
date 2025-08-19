%%----------------------------------------------------
%  BOSS相关处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(M_BOSS_VER, 2).  %% BOSS版本号

-define(extra_boss_month_card1, 1).   %% 月卡1BOSS
-define(extra_boss_month_card2, 2).   %% 月卡2BOSS

%% 角色BOSS数据信息
-record(m_boss, {
    ver = ?M_BOSS_VER     
    ,boss_list = []         %% 个人BOSS挑战信息
    ,world_num_time = 0     %% 世界BOSS次数增加时间
    ,world_can_num = 0      %% 世界BOSS剩余挑战次数
    ,world_had_num = 0      %% 世界BOSS剩余挑战次数
    ,world_buy_num = 0      %% 世界BOSS购买次数
    ,world_remind = []      %% 世界BOSS提醒设置
    ,extra_boss = []        %% 额外BOSS挑战次数
}).

%% 个人BOSS数据
-record(boss, {
    id = 0          %% BOSS_ID
    ,win = 0        %% 累计挑战胜利次数
    ,status = 0     %% 状态（0:未挑战 1:已挑战)
}).

%% 世界BOSS信息数据
-record(world_boss, {
    id = 0          %% BOSS_ID
    ,hp = 0         %% 当前血量
    ,hp_max = 0     %% 最大血量
    ,rnum = 0       %% 挑战人数
    ,start_time = 0 %% 开始时间
    ,ref_time = 0   %% 下次刷新时间
    ,role_list = [] %% 挑战信息记录
    ,kill_log = []  %% 击杀日志
}).

%% 角色挑战信息记录
-record(world_boss_role, {
    id = {0, <<>>}  %% 角色ID
    ,name = <<>>    %% 名称
    ,sex = 0        %% 性别
    ,face = 0       %% 头像
    ,lev = 0        %% 等级 
    ,hurt = 0       %% 伤害值
    ,power = 0      %% 战力
    ,time = 0       %% 最后挑战时间
}).

%%--------------------配置数据------------------

%% 个人BOSS配置数据
-record(boss_data, {
    id = 0              %% BOSS_ID
    ,name = <<>>        %% 名称
    ,lev = 0            %% 等级
    ,base_items = []    %% 基本奖励
    ,drop_ids = []      %% 掉落奖励
    ,month_boss_tag = 0 %% 月卡BOSS限制
    ,show_lev = 0       %% 显示等级
    ,first_items = []   %% 首通奖励
    ,hook_lose = []     %% 扫荡消耗
}).

%% 世界BOSS配置数据
-record(world_boss_data, {
    id = 0              %% BOSS_ID
    ,name = <<>>        %% 名称
    ,lev = 0            %% 等级
    ,ref_time = 0       %% 刷新复活时间
    ,ref_item_num = 0   %% 刷新道具数量
    ,base_items = []    %% 基本奖励
    ,show_lev = 0       %% 显示等级 
}).
