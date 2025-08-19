%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 联盟技能
%%% @end
%%% Created : 19 Jun 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

%% 版本号
-define(guild_skill_ver, 2).                    % 联盟技能版本号
-define(guild_skill_group_ver, 1).              % 技能组结构版本号
-define(guild_skill_break_group_ver, 1).        % 突破后技能组结构版本号

-define(guild_skill_group_max_lev, guild_skill_data:get_const(max_lv)). %%公会技能最大等级
-define(pvp_reset_consume_var1, guild_skill_data:get_const(pvp_reset_consume_var1)). %% pvp重置消耗计算公式参数1
-define(pvp_reset_consume_var2, guild_skill_data:get_const(pvp_reset_consume_var2)). %% pvp重置消耗计算公式参数2
-define(pvp_first_reset_consume, guild_skill_data:get_const(pvp_first_reset_consume)). %% pvp首次重置固定消耗钻石数
%% 角色联盟技能结构
-record(m_guild_skill, {
    %% 版本号
    ver = ?guild_skill_ver                      ::pos_integer()
    %% 技能列表[#guild_skill_group{}]
    , groups = []                               ::list()
    %%突破后的属性加成#guild_skill_break_group{}
    ,break_groups = []                           ::list()
}).

%% 技能组结构
-record(guild_skill_group, {
     %% 版本号
     ver = ?guild_skill_group_ver
     %% 英雄职业
     , career = 0
     %% 当前分组id
     , group_id = 0
     %% 当前组已激活的技能id列表
     , skill_ids = []
     %% 已全部激活的分组id
     , group_ids = []
}).

%% 突破后技能组结构
-record(guild_skill_break_group, {
    %% 版本号
    ver = ?guild_skill_break_group_ver  ::pos_integer()
    %% 英雄职业
    , career = 0                        ::pos_integer()
    %% 属性id信息{id, lev}
    , attr_formation = []               ::list()
    %% 技能信息{skillId, lev}
    , skill_formation = {0, 0}          ::tuple()
    %% 额外参数
    ,ext = []                           ::list()
}).
