%%----------------------------------------------------
% 万圣奇境boss
%% @author linguohui
%%----------------------------------------------------
%% 版本号
-define(MONOPOLY_DUNGEONS_VER, 1).   %%万圣奇境版本号
-define(MONOPOLY_DUNGEONS_STAGE_VER, 1). %%阶段信息版本号
-define(MONOPOLY_DUNGEONS_BOSS_VER, 1). %%单个boss信息版本号
%%-define(MONOPOLY_DUNGEONS_BOSS_ROLE_VER, 1). %%万圣奇境boss玩家数据版本号
-define(MONOPOLY_DUNGEONS_STAGE_RANK, 1). %%阶段个人排行榜版本号
-define(MONOPOLY_DUNGEONS_GUILD_RANK, 1). %%阶段公会排行榜版本号
-define(MONOPOLY_DUNGEONS_GUILD_STAGE_RANK, 1). %%阶段公会具体排行榜版本号

-define(monopoly_combat_id, monopoly_dungeons_data:get_const(monopoly_combat_id)). %%挑战券id
-define(monopoly_follow_combat_id, monopoly_dungeons_data:get_const(monopoly_follow_combat_id)). %%可追击的Boss_id
-define(monopoly_buff_max, monopoly_dungeons_data:get_const(monopoly_buff_max)). %%Buff最大数值


-define(monopoly_buff_atk, 1).              %%攻击buff
-define(monopoly_buff_hp, 2).               %%血量buff

%%阶段个人排行榜
-record(stage_rank, {
    %%版本号
    ver = ?MONOPOLY_DUNGEONS_STAGE_RANK            ::pos_integer()
    %%玩家id
    ,id = {0, <<>>}                                 ::tuple()
    %%玩家名字
    ,name = <<>>                                    ::string()
    %%总伤害量
    ,dps = 0                                        ::pos_integer()
    %%上榜时间戳
    ,unixtime = 0                                   ::pos_integer()
    %%等级
    ,lev = 0                                        :: pos_integer()
    %%头像id
    ,face_id = 0                                    :: pos_integer()
    %%头像框基础Id
    ,avatar_bid = 0                                 :: pos_integer()
    %%战力
    ,power = 0                                       :: pos_integer()
}).

%%单个boss信息
-record(dungeons_boss, {
    %%版本号
    ver = ?MONOPOLY_DUNGEONS_BOSS_VER               ::pos_integer()
    %%Boss唯一id
    ,id = 0                                         ::pos_integer()
    %%boss基础id
    ,base_id = 0                                    ::pos_integer()
    %%当前血量
    ,hp = 0                                         ::pos_integer()
    %%最大血量
    ,max_hp = 0                                     ::pos_integer()
}).

%%阶段信息
-record(dungeons_stage, {
    %%版本号
    ver = ?MONOPOLY_DUNGEONS_STAGE_VER              ::pos_integer()
    %%阶段id
    ,id = 0                                         ::pos_integer()
    %%探索值
    ,develop = 0                                    ::pos_integer()
    %%boss信息
    ,boss_list = []                                 ::list()
    %%个人排行榜#stage_rank{}
    ,rank = []                                      ::list()
}).

%% 万圣奇境boss数据
-record(monopoly_dungeons, {
      %% 版本号
    ver = ?MONOPOLY_DUNGEONS_VER                      ::pos_integer()
    %%公会id
    ,id = {0, <<>>}                                   ::tuple()
    %%活动id
    ,camp_id = 0                                      ::pos_integer()
    %%阶段信息#dungeons_stage{}
    ,stage_list = []                                  ::list()
    %%buff列表{atom, val}
    ,buffs = []                                       ::list()
}).

%% 万圣奇境boss玩家数据 已废弃
%%-record(m_monopoly_dungeons, {
%%    %% 版本号
%%    ver = ?MONOPOLY_DUNGEONS_BOSS_ROLE_VER             ::pos_integer()
%%    %% 当前活动id
%%    ,camp_id = 0                                       ::pos_integer()
%%    %% 已领取每个boss奖励{StageId, Id}
%%    ,reward = []                                        ::list()
%%    %% 已领取每个阶段公会排行榜奖励StageId
%%    ,rank_reward = []                                   ::list()
%%}).

%% 万圣奇境公会具体排行榜数据
-record(guild_stage_rank, {
    %%版本号
    ver = ?MONOPOLY_DUNGEONS_GUILD_STAGE_RANK         ::pos_integer()
    %%公会id
    ,id = {0, <<>>}                                  ::tuple()
    %%公会名字
    ,name = <<>>                                     ::string()
    %%总伤害量
    ,dps = 0                                          ::pos_integer()
    %%操作的时间戳
    ,unixtime = 0                                     ::pos_integer()
    %%是否奖励过
    ,is_reward = ?false                               ::boolean()
    %%会长名字
    ,leader_name = <<>>                                ::string()
    %%成员数量
    ,member = 0                                        ::pos_integer()
    %%成员最大数量
    ,members_max = 0                                  ::pos_integer()
    %%公会等级
    ,lev = 0                                           ::pos_integer()
}).

%% 万圣奇境公会排行榜数据
-record(monopoly_dungeons_guild_rank, {
    %%版本号
    ver = ?MONOPOLY_DUNGEONS_GUILD_RANK             ::pos_integer()
    %%阶段id
    ,id = 0                                           ::pos_integer()
    %%阶段排行榜
    ,stage_guild_rank = []                          ::list()
}).

