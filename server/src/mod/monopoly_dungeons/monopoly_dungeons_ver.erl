%%----------------------------------------------------
%% 万圣奇境版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_dungeons_ver).
-export([
    do/1
    ,do_rank/1
]).
-include("common.hrl").
-include("role.hrl").
-include("monopoly_dungeons.hrl").

%%版本转换
do(Data = #monopoly_dungeons{ver = ?MONOPOLY_DUNGEONS_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("万圣奇境数据版本转换未知旧数据"),
    {ok, Data}.

%%公会Boss伤害排行榜版本转换
do_rank(Data = #monopoly_dungeons_guild_rank{ver = ?MONOPOLY_DUNGEONS_GUILD_RANK}) ->
    {ok, Data};
do_rank(Data) ->
    ?ERR("万圣奇境公会排行榜数据版本转换未知旧数据"),
    {ok, Data}.