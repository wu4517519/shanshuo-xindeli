%%----------------------------------------------------
% 天界副本
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(m_dungeon_heaven_ver, 1).           %% 版本号
-define(heaven_chapter_ver, 1).             %% 版本号
-define(heaven_dun_ver, 1).                 %% 版本号

%% 常量
%% 章节奖励领取状态
-define(dungeon_heaven_award_state_none, 0).        %% 未达成
-define(dungeon_heaven_award_state_award, 1).       %% 可领取
-define(dungeon_heaven_award_state_finish, 2).      %% 已领取

%% 关卡通关状态
-define(dungeon_heaven_dun_state_none, 0).          %% 未开启
-define(dungeon_heaven_dun_state_combat, 1).         %% 可挑战
-define(dungeon_heaven_dun_state_finish, 2).        %% 已通关

%% 阵容类型
-define(dungeon_heaven_dun_formation_type_1, 1).         %% 普通关阵容
-define(dungeon_heaven_dun_formation_type_2, 2).        %% boss关阵容

%% 天界副本
-record(m_dungeon_heaven, {
    ver = ?m_dungeon_heaven_ver
    ,count = 0               %% 今日剩余挑战次数
    ,buy_count = 0           %% 今日已购买挑战次数
    ,chapter_list = []       %% 章节信息#heaven_chapter{}
    ,formations = []         %% 阵容信息 [{普通关, [{队伍序号, 阵法类型， #formation_pos{}，使用的圣器id}]}, {boss关, [{队伍序号, 阵法类型， #formation_pos{}，使用的圣器id}]}]
}).

%% 章节信息
-record(heaven_chapter, {
    ver = ?heaven_chapter_ver
    ,id = 0                  %% 章节id
    ,star = 0                %% 章节当前星数
    ,chapter_awards = []     %% 章节奖励{id, state}
    ,dun_list = []           %% 副本信息{id, #heaven_dun{}}
}).

%% 副本信息
-record(heaven_dun, {
    ver = ?heaven_dun_ver
    ,id = 0                  %% 副本编号
    ,state = 0               %% 挑战状态(0:未开启， 1:可挑战  2:已通关)
    ,star = 0                %% 通关星数
    ,star_info = []          %% 星数信息
}).
