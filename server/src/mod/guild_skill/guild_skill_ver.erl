%%----------------------------------------------------
%% 公会技能版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_skill_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild_skill.hrl").

%% 公会技能数据版本转换
do({m_guild_skill, Ver = 1, Groups}) ->
    BreakGroups = [],
    do({m_guild_skill, Ver + 1, Groups, BreakGroups});
do(Data = #m_guild_skill{ver = ?guild_skill_ver, groups = Groups, break_groups = BreakGroups}) ->
    NewGroups = [do_groups(SingleGroup) || SingleGroup <- Groups],
    NewBreakGroups = [do_break_groups(SingleBreakGroups) || SingleBreakGroups <- BreakGroups],
    {ok, Data#m_guild_skill{groups = NewGroups, break_groups = NewBreakGroups}};
do(_) ->
    {false, ?T("公会技能数据转换失败")}.

%%转换技能组数据
do_groups(Data = #guild_skill_group{ver = ?guild_skill_group_ver}) ->
    Data;
do_groups(Data) ->
    ?ERR("技能组数据转换失败"),
    Data.

%% 突破后技能组数据版本转换
do_break_groups(Data = #guild_skill_break_group{ver = ?guild_skill_break_group_ver}) ->
    Data;
do_break_groups(Data) ->
    ?ERR("突破后技能组数据转换失败"),
    Data.



