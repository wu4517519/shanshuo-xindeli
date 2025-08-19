%%%-------------------------------------------------------------------
%%公会秘境Boss
%%% @author linguohui
%%%-------------------------------------------------------------------
-define(guild_secret_area_ver, 2).                     %% 公会秘境版本号
-define(guild_boss_ver, 2).                            %% 秘境Boss版本号
-define(guild_secret_area_rank_ver, 1).                %% 秘境Boss排行榜版本号
-define(secret_rank_ver, 1).                           %% 排行榜细节版本号
-define(role_rank_ver, 2).                             %% 玩家排行榜版本号

-define(guild_secret_free_time, guild_secret_area_data:get_const(guild_secret_free_time)).     %%每天有X次免费挑战次数
-define(guild_secret_buy_time, guild_secret_area_data:get_const(guild_secret_buy_time)).       %%每天X次购买次数
-define(guild_secret_open_lev, guild_secret_area_data:get_const(guild_secret_open_lev)).       %%公会等级达到X级时解锁公会秘境
-define(guild_secret_init_boss, guild_secret_area_data:get_const(guild_secret_init_boss)).     %%初始化Boss的id
-define(treasure_item_amount, guild_secret_area_data:get_const(treasure_item_amount)).         %%宝库奖励数量
-define(boss_reset_interval, guild_secret_area_data:get_const(boss_reset_interval)).           %%boss开启后下一次再开启后所需等待的时间
-define(player_reset_interval, guild_secret_area_data:get_const(player_reset_interval)).       %%玩家刷新挑战次数后下一次再能刷新挑战次数所需等待的时间

%% 秘境Boss信息
-record(boss_detail, {
    %% 版本号
    ver = ?guild_boss_ver                       :: pos_integer()
    %% Boss基础Id
    ,bid = 0                                    :: pos_integer()
    %% 当前血量
    ,hp = 0                                     :: pos_integer()
    %% 最大血量
    ,max_hp = 0                                 :: pos_integer()
    %% 结束的时间戳
    ,end_time = 0                               :: pos_integer()
    %% 结算时间戳
    ,count_time = 0                             :: pos_integer()
    %%被击杀时间戳 （血条为0的时候）
    ,kill_time = 0                              ::pos_integer()
}).

%% 公会秘境信息
-record(guild_secret_area, {
    %% 版本号
    ver = ?guild_secret_area_ver             :: pos_integer()
    %% 公会ID
    ,id = {0, <<>>}                          :: {pos_integer(), binary()}
    %% 当前挑战Boss信息
    ,boss_detail = #boss_detail{}            :: tuple()
    %%可讨伐boss的id
    ,boss_list = []                          :: list()
    %%已讨伐的次数
    ,number = 0                              :: pos_integer()
    %%超时的Boss的id
    ,fail_boss_list = []                     ::pos_integer()
    %%上一次开始讨伐boss的时间戳
    ,last_crusade = 0                        ::pos_integer()
}).

%%玩家排行榜信息
-record(role_rank, {
    %%版本号
    ver = ?role_rank_ver                     :: pos_integer()
    %%玩家id
    ,r_id = {0, <<>>}                          :: tuple()
    %%等级
    ,lev = 0                                 :: pos_integer()
    %%头像id
    ,face_id = 0                             :: pos_integer()
    %%头像框基础Id
    ,avatar_bid = 0                          :: pos_integer()
    %%名字
    ,name = <<>>                             :: string()
    %%总伤害
    ,dps = 0                                 :: pos_integer()
    %%排行
    ,rank = 0                                :: pos_integer()
    %%最大伤害
    ,max_dps = 0                             :: pos_integer()
    %%战力
    ,power = 0                               :: pos_integer()
    %%自定义头像时间
    ,face_update_time = 0                    ::pos_integer()
    %%自定义头像时间
    ,face_file = <<>>                        ::string()
}).

%% 排行榜细节
-record(secret_rank, {
    %% 版本号
    ver = ?secret_rank_ver                  :: pos_integer()
    %%number
    ,number = 0                             :: pos_integer()
    %%关卡id
    ,chapter_id = 0                         :: pos_integer()
    %% 玩家排行榜信息#role_rank{}
    ,dps_list = []                          :: list()
}).

%% 公会秘境排行榜
-record(guild_secret_area_rank, {
    %% 版本号
    ver = ?guild_secret_area_rank_ver       :: pos_integer()
    %% 公会ID
    ,id = {0, <<>>}                         :: {pos_integer(), binary()}
    %% 排行榜细节#secret_rank{}
    ,rank_detail = []                       :: list()
}).
