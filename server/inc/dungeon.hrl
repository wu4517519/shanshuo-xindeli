%%----------------------------------------------------
%  副本
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(M_DUNGEON_VER, 6).  %% 副本基础数据版本号

-define(dun_mode_normal, 1).    %% 普通难度

-define(dun_first_id, 10010).   %% 第一关ID

-define(dun_status_no_open, 0).  %% 未开始
-define(dun_status_makeing, 1).  %% 制作中
-define(dun_status_combat, 2).   %% 可挑战
-define(dun_status_finish, 3).   %% 已通关

-define(dun_chapter_award_none, 0).  %% 进行中
-define(dun_chapter_award_award, 1). %% 可领取
-define(dun_chapter_award_finish, 2).%% 已领取

%% 角色副本信息
-record(m_dungeon, {
    ver = ?M_DUNGEON_VER
    ,mode = ?dun_mode_normal   %% 当前挂机难度
    ,chapter_id = 0            %% 当前挂机章节
    ,dun_id = 0                %% 当前挂机关卡
    ,max_dun_id = 0            %% 最大通关关卡
    ,last_hook_time = 0        %% 最后挂机时间
    ,list = []                 %% 当前关卡情况 {Mode, [#dun_chapter{}]}
    ,drop_idx = 0              %% 掉落次数限制
    ,ext_reward = []           %% 通关额外奖励
    ,buff_list = []            %% buff列表信息 {BuffId, EndTime}
    ,fast_combat_add_time = 0  %% 快速作战增加时间
    ,auto_combat_id = 0        %% 自动挑战开始关卡ID
    ,auto_combat_num = 0       %% 自动挑战关数
    ,auto_combat_items = []    %% 自动挑战道具信息
    ,chapter_awrads = []       %% 章节奖励{}
    ,is_first = 1              %% 是否首次挑战当前关卡
    ,acc_hook_time = 0         %% 累计挂机时间
    ,acc_hook_items = []       %% 累计挂机奖励
}).

%% 副本章节信息
-record(dun_chapter, {
    id = 0              %% 章节ID
    ,status = 0         %% 是否全部通关
    ,list = []          %% 关卡列表[#dungeon{}]
}).

%% 关卡信息
-record(dungeon, {
    id = 0           %% 关卡ID
    ,status = 0      %% 关卡状态
    ,cool_time = 0   %% 冷却时间
    ,auto_num = 0    %% 今天扫荡次数
}).

%% 剧情副本 配置数据 
-record(dungeon_data, {
    id = 0                      %% 关卡ID
    ,name = <<>>                %% 名称
    ,chapter_id = 0             %% 章节ID
    ,mode = ?dun_mode_normal    %% 难度模式
    ,next_id = 0                %% 下个关卡
    ,unit_id = 0                %% 战斗单位ID
    ,items = []                 %% 战斗固定奖励
    ,drop_ids = []              %% 掉落ID
    ,hook_unit_id = 0           %% 挂机单位ID
    ,hook_items = []            %% 挂机固定奖励
    ,hook_drop_ids = []         %% 挂机掉落ID
    ,hook_lev_add = []          %% 挂机等级奖励加成
    ,time = 0                   %% 挑战冷却
    ,is_big = 0                 %% 是否大关卡
    ,energy_max = 0             %% 冒险值上限
    ,auto_items = []            %% 扫荡奖励
    ,power = 0                  %% 战力
    ,lev_limit = 0              %% 等级限制
    ,floor = 0                  %% 第几关
}).

%% 录像数据
-record(dungeon_replay_log, {
    type = 0                      :: non_neg_integer()                      %% 通关记录类型(1:最少时间  2:最低战力 3:最近通关)
    ,rid = 0                      :: non_neg_integer()                      %% 玩家id
    ,sid = 0                      :: binary()                               %% 玩家服务器id
    ,name = <<>>                  :: binary()                               %% 名字
    ,face_id = 0                  :: non_neg_integer()                      %% 头像
    ,time = 0                     :: non_neg_integer()                      %% 通关时间
    ,power = 0                    :: non_neg_integer()                      %% 战力
    ,repaly_id = 0                :: non_neg_integer()                      %% 录像
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 副本录像数据
-record(dungeon_replay, {
    dun_id = 0                    :: non_neg_integer()                      %% 副本
    ,replays = []                 :: [#dungeon_replay_log{}]                    %% 录像信息
}).
