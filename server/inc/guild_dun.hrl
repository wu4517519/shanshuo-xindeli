%%----------------------------------------------------
% 联盟副本
%% @author liufenglin
%%----------------------------------------------------

-define(box_type, [gold_box, hero_soul_box, guild_box, coin_box]). %% 联盟副本宝箱类型

%% 版本信息
-define(var_m_guild_dun, 2). %% 玩家联盟副本版本
-define(var_guild_dun, 2). %% 联盟副本信息版本
-define(var_guild_dun_box, 1). %% 联盟副本宝箱信息版本
-define(var_guild_dun_rank_guild, 1). %% 联盟副本联盟排行榜版本
-define(var_guild_dun_rank_boss, 1). %% 联盟副本boss伤害排行榜版本
-define(var_guild_dun_rank_role, 3). %% 联盟副本boss伤害排行榜玩家信息版本

%% 联盟副本信息
-record(guild_dun, {
    var = ?var_guild_dun
    ,id = {0, <<>>}       %% 联盟ID
    ,f_id = 0             %% 当前副本ID
    ,max_id = 0           %% 最高副本ID
    ,boss_list = []        %% boss血量 [{id, hp}|..]
    ,box_award = []      %% 宝箱奖励[#guild_dun_box|...]
    ,rank_list = []      %% 排行数据[{排名, 名字, 职务, 挑战次数, 总伤害}|...]
    ,unit_hp   = []      %% boss战斗怪物血量 [{bossId, [{unitBid, hp}|..]}|..]
    ,buff_lev = 0        %% Buff等级
    ,buff_end_time = 0   %% buff结束时间戳
    ,day_dps = 0         %% 每日伤害总量
    ,assemble_time = 0   %% 冷却结束时间
}).

%% 联盟副本宝箱信息
-record(guild_dun_box, {
    var = ?var_guild_dun_box
    ,boss_id = 0          %% Boss_ID
    ,award_list = []      %% 宝箱奖励[{box_id, item_id, item_num, owner_name}|...]
}).

%% 联盟副本联盟排行榜
-record(guild_dun_rank_guild, {
    var = ?var_guild_dun_rank_guild
    ,rank = 0             %% 排名
    ,gid = {0, <<>>}      %% 联盟ID
    ,name = <<>>          %% 联盟名
    ,r_name = <<>>        %% 联盟盟主名
    ,max_id = 0           %% 最高副本ID
    ,time = 0             %% 达成时间
    ,day_dps = 0          %% 每日总伤害
    %% 盟主ID
    ,leader_id = {0, <<>>}
}).

%% 联盟副本boss伤害排行榜
-record(guild_dun_rank_boss, {
    var = ?var_guild_dun_rank_boss
    ,boss_id              %% bossid
    ,list                 %% 排行列表(只存100个#guild_dun_rank_role{}数据)
}).

%% 联盟副本boss伤害排行榜玩家信息
-record(guild_dun_rank_role, {
    var = ?var_guild_dun_rank_role
    ,rank = 0             %% 排名
    ,r_id = {0, <<>>}     %% 玩家ID
    ,name = <<>>          %% 玩家名
    ,boss_id = 0          %% boss_id
    ,all_dps = 0          %% 总dps
    %% 头像框基础id
    ,avatar_bid = 0
    %% 等级
    ,lev = 0           ::non_neg_integer()
    %% 联盟名
    ,family_name = <<>>  ::bitstring()
    %% 头像ID
    ,face_id = 0       ::non_neg_integer()
    %% 战力
    ,power = 0          ::non_neg_integer()
    %% 伤害达成时间
    ,time = 0
    %% 形象id
    ,look_id = 0       ::pos_integer()
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 玩家联盟副本永久信息
-record(m_guild_dun, {
     var = ?var_m_guild_dun
    ,formation_list = []        %% 阵位信息
    ,dps_list = []              %% boss伤害列表[{boss_id, dps}]
    ,first_list = []                  %% 已领取的首通奖励ID[ID|...]
}).

