%%----------------------------------------------------
%% 联盟背包版本处理
%%
%% @author
%%----------------------------------------------------
-module(guild_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").

%% @doc 联盟背包版本处理
do({guild_bag, Ver = 1, Id, PId, Name, Post, Lev, JoinTime, QuitTime, SendTime, SendNum, RecvNum}) ->
    TrueQuitTime = 0,
    QuitPost = 0,
    do({guild_bag, Ver + 1, Id, PId, Name, Post, Lev, JoinTime, QuitTime, SendTime, SendNum, RecvNum, TrueQuitTime, QuitPost});
do(GuildBag = #guild_bag{ver = ?GUILD_BAG_VER}) ->
    {ok, GuildBag};
do(GuildBag) ->
    ?ERR("未知的旧数据:~w", [GuildBag]),
    {ok, GuildBag}.
