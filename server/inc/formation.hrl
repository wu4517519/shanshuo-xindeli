%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 27. 二月 2017 17:27
%%%-------------------------------------------------------------------

-ifndef(FROMATION_H_).
-define(FROMATION_H_, 1).

-define(FORMATION_VER, 1).

-define(FIRST_FORMATION_TYPE, 1).  %% 无阵

-define(FORMATION_OBJECT_TYPE_ROLE, 1).   %% 主角
-define(FORMATION_OBJECT_TYPE_PARTNER, 2).   %% 伙伴

-define(INIT_FORMATION_BY_POWER, 1).   %% 根据战力初始化阵型
-define(INIT_FORMATION_BY_CHAPTER, 2).   %% 根据战力初始化阵型
-define(INIT_FORMATION_BY_PHYSICAL, 3).   %% 根据物理输出初始化阵型
-define(INIT_FORMATION_BY_SPELL, 4).   %% 根据法术输出

-define(FORMATION_MAX_POS, 5).  %% 阵法最大上阵人数

%% 阵法功能类型
-define(FORMATION_SYS_TYPE_CHAPTER, 0).         %% 剧情
-define(FORMATION_SYS_TYPE_ARENA, 1).           %% 竞技场
-define(FORMATION_SYS_TYPE_ADVENTURE, 2).       %% 神界冒险
-define(FORMATION_SYS_TYPE_ADVENTURE_ATK, 3).   %% 神界冒险 掠夺
-define(FORMATION_SYS_TYPE_GUILD_DUN, 4).       %% 联盟副本
-define(FORMATION_SYS_TYPE_ARENA_CHAMPION, 6).  %% 周冠军赛
-define(FORMATION_SYS_TYPE_ENDLESS, 7).         %% 无尽试炼
-define(FORMATION_SYS_TYPE_ZS_WAR, 8).          %% 众神战场
-define(FORMATION_SYS_TYPE_SKY_LADDER, 9).      %% 天梯赛
-define(FORMATION_SYS_TYPE_EXPEDITION, 10).     %% 远征
-define(FORMATION_SYS_TYPE_ARENA_ELITE, 11).    %% 精英赛
-define(FORMATION_SYS_TYPE_ELEMENT_WATER, 12).  %% 元素神殿--水
-define(FORMATION_SYS_TYPE_ELEMENT_FIRE, 13).   %% 元素神殿--火
-define(FORMATION_SYS_TYPE_ELEMENT_WIND, 14).   %% 元素神殿--风
-define(FORMATION_SYS_TYPE_ELEMENT_LIGHT, 15).  %% 元素神殿--光
-define(FORMATION_SYS_TYPE_ELEMENT_DARK, 16).   %% 元素神殿--暗
-define(FORMATION_SYS_TYPE_STAR_TOWER, 17).     %% 试练塔
-define(FORMATION_SYS_TYPE_HOLIDAY_BOSS, 18).     %% 活动boss
-define(FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, 19).  %% 跨服竞技场进攻
-define(FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF, 20).  %% 跨服竞技场防守
-define(FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW, 21). %% 新版活动BOSS
-define(FORMATION_SYS_TYPE_ROLE_ROOM, 22). %% 个人空间
-define(FORMATION_SYS_TYPE_ADVENTURE_MINE_ATK, 23).  %% 矿战进攻阵容
-define(FORMATION_SYS_TYPE_ARENA_CLUSTER_CHAMPION, 24).  %% 竞技场 跨服冠军赛
-define(FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_ORDER, 25).  %% 开学副本 关卡怪物
-define(FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_BOSS, 26).  %% 开学副本 Boss
-define(FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS, 27).  %% 公会秘境Boss
-define(FORMATION_SYS_TYPE_ARENA_TEAM, 28).  %% 组队竞技场
-define(FORMATION_SYS_TYPE_MONOPOLY_MAPS, 29).  %% 大富翁
-define(FORMATION_SYS_TYPE_MONOPOLY_DUNGEONS, 30).  %% 万圣奇境
-define(FORMATION_SYS_TYPE_SECRET_DUN, 31).  %% 位面
-define(FORMATION_SYS_TYPE_HOLIDAY_NIAN, 32).  %% 年兽
-define(FORMATION_SYS_TYPE_VALENTINE_BOSS, 33).  %% 情人节boss
-define(FORMATION_SYS_TYPE_ENDLESS_WATER, 34).         %% 无尽试炼水类型
-define(FORMATION_SYS_TYPE_ENDLESS_FIRE, 35).         %% 无尽试炼火类型
-define(FORMATION_SYS_TYPE_ENDLESS_WIND, 36).         %% 无尽试炼风类型
-define(FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK, 37).         %% 无尽试炼光暗
-define(FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM, 38).         %% 活动组队竞技场
-define(FORMATION_SYS_TYPE_PRACTISE_TOWER, 39).  %% 新服演武

%% 阵容保存在独立模块里的阵容类型
-define(FORMATION_SYS_TYPE_ARENA_ELITE_NORMAL, 93).    %% 精英赛(普通)
-define(FORMATION_SYS_TYPE_PLANES, 94).               %% 位面
-define(FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 95).   %% 巅峰冠军赛
-define(FORMATION_SYS_TYPE_DUNGEON_HEAVEN_BOSS, 97).    %%天界副本(BOSS)
-define(FORMATION_SYS_TYPE_DUNGEON_HEAVEN, 98).       % 天界副本(普通)
-define(FORMATION_SYS_TYPE_ARENA_ELITE_KING, 99).         %% 王者赛

%%全部阵法类型 后续有新加的这里也需要加上 用于精灵布阵的初始化操作
-define(all_formation_type, [?FORMATION_SYS_TYPE_CHAPTER, ?FORMATION_SYS_TYPE_ARENA, ?FORMATION_SYS_TYPE_ADVENTURE, ?FORMATION_SYS_TYPE_GUILD_DUN,
                            ?FORMATION_SYS_TYPE_ARENA_CHAMPION, ?FORMATION_SYS_TYPE_ENDLESS, ?FORMATION_SYS_TYPE_SKY_LADDER, 
                            ?FORMATION_SYS_TYPE_ARENA_ELITE, ?FORMATION_SYS_TYPE_ELEMENT_WATER, ?FORMATION_SYS_TYPE_ELEMENT_FIRE, ?FORMATION_SYS_TYPE_ELEMENT_WIND, ?FORMATION_SYS_TYPE_ELEMENT_LIGHT,
                            ?FORMATION_SYS_TYPE_ELEMENT_DARK, ?FORMATION_SYS_TYPE_STAR_TOWER, ?FORMATION_SYS_TYPE_HOLIDAY_BOSS, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF,
                            ?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW, ?FORMATION_SYS_TYPE_ROLE_ROOM, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_CHAMPION, ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_ORDER,
                            ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_BOSS, ?FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS, ?FORMATION_SYS_TYPE_ARENA_TEAM, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS, ?FORMATION_SYS_TYPE_MONOPOLY_DUNGEONS,
                            ?FORMATION_SYS_TYPE_SECRET_DUN, ?FORMATION_SYS_TYPE_HOLIDAY_NIAN, ?FORMATION_SYS_TYPE_VALENTINE_BOSS, ?FORMATION_SYS_TYPE_ENDLESS_WATER, ?FORMATION_SYS_TYPE_ENDLESS_FIRE,
                            ?FORMATION_SYS_TYPE_ENDLESS_WIND, ?FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK, ?FORMATION_SYS_TYPE_PLANES, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, ?FORMATION_SYS_TYPE_DUNGEON_HEAVEN_BOSS,
                            ?FORMATION_SYS_TYPE_DUNGEON_HEAVEN, ?FORMATION_SYS_TYPE_ARENA_ELITE_KING, ?FORMATION_SYS_TYPE_ARENA_ELITE_NORMAL, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM, ?FORMATION_SYS_TYPE_PRACTISE_TOWER]).

%%多队伍的玩法类型
-define(all_more_team_type, [?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF,
                                ?FORMATION_SYS_TYPE_DUNGEON_HEAVEN_BOSS, ?FORMATION_SYS_TYPE_ARENA_ELITE_KING]).


-define(all_formation_sys_type, [?FORMATION_SYS_TYPE_ARENA, ?FORMATION_SYS_TYPE_ADVENTURE,
                                    ?FORMATION_SYS_TYPE_GUILD_DUN, ?FORMATION_SYS_TYPE_ARENA_CHAMPION, ?FORMATION_SYS_TYPE_ENDLESS,
                                    ?FORMATION_SYS_TYPE_SKY_LADDER, ?FORMATION_SYS_TYPE_ENDLESS_WATER, ?FORMATION_SYS_TYPE_ENDLESS_FIRE,
                                    ?FORMATION_SYS_TYPE_ENDLESS_WIND, ?FORMATION_SYS_TYPE_ENDLESS_LIGHT_DARK]). %% 所有功能阵法

-define(resonate_formation_sys_type, [?FORMATION_SYS_TYPE_CHAPTER, ?FORMATION_SYS_TYPE_STAR_TOWER, ?FORMATION_SYS_TYPE_GUILD_DUN, ?FORMATION_SYS_TYPE_ELEMENT_WATER, ?FORMATION_SYS_TYPE_ELEMENT_FIRE,
    ?FORMATION_SYS_TYPE_ELEMENT_WIND, ?FORMATION_SYS_TYPE_ELEMENT_LIGHT, ?FORMATION_SYS_TYPE_ELEMENT_DARK]).

-record(m_formation, {
    ver = ?FORMATION_VER,
    list = [],         %% 阵法列表 {Type, Lev, Exp}
    use_lineup = 1,    %% 正在使用的
    all_lineups = [],  %% 其他战斗类型的阵容  [#formation_lineup{}]
    sys_formations = []%% 系统阵法列表 
}).

%% 系统阵法
-record(formation_sys, {
    id = ?FORMATION_SYS_TYPE_ARENA
    ,type = 1
    ,pos_info = []
    ,hallows_id = 0
}).

%% 阵容
-record(formation_lineup, {
     id = 1
    ,name = <<>>
    ,power = 0
    ,pos_info = []
    ,max_power = 0
    ,type = ?FIRST_FORMATION_TYPE
    ,hallows_id = 0
}).

-record(formation_pos, {
    pos
    ,id = 0
}).

-record(formation_base_p, {
    id
    ,lev
    ,exp
    ,pos_info
    ,formation_list
    ,power
    ,hallows_id = 0
    ,all_lineups
}).

-record(formation_fight_info, {pos, fight_pos, id = 0}).

%% 实时切磋里面两边角色的数据
-record(pk_formation_info, {id, name, formation, ffor_target, power, is_ready = false, guild_name = <<>>,
    lev = 0, face_id, pid = none}).  %% pid 为 角色进程PID


%%% 协议
-record(formation_info_p, {
    id = 0
    ,name = <<>>
    ,power = 0
    ,pos_info = []
}).

-record(formation_data, {type ,pos ,need_lev, name, need_items = [], restrain_s = [], restrain_w = []}).

-record(formation_attr_data, {
    type
    ,lev
    ,expend = []
    ,attr_1  = []
    ,attr_2  = []
    ,attr_3  = []
    ,attr_4  = []
    ,attr_5  = []
    ,attr_6  = []
    ,attr_7  = []
    ,attr_8  = []
    ,attr_9  = []
    ,power
}).
-endif.
