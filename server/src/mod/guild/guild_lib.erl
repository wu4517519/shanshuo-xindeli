%%----------------------------------------------------
% 公会通用接口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_lib).
-export([
    list/0
    ,get_guild_log/1
    ,list_base/0
    ,pid/1
    ,elem/2
    ,info/2
    ,get_leader/1
    ,switch_leader/1
    ,get_member_post/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 获取所有公会列表 如没有特别需要，请不要直接调用此接口
-spec list() -> [#guild{}].
list() ->
    case catch ets:tab2list(guild_list) of 
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 获取公会日志信息
-spec get_guild_log(tuple()) -> ok.
get_guild_log(Key) ->
    case ets:lookup(guild_log, Key) of
        [I] -> I;
        _ -> #guild_log{key = Key}
    end.

%% @doc 获取公会基本数据信息
-spec list_base() -> [#guild{}].
list_base() ->
    ets:select(guild_list, ets:fun2ms(fun(G) -> G#guild{members = [], sign = <<>>} end)).

%% @doc 获取玩家在公会中的职位
-spec get_member_post(#role{}) -> pos_integer().
get_member_post(#role{guild_bag = #guild_bag{id = {0, <<>>}}}) -> {error, not_found};
get_member_post(#role{id = RoleId, guild_bag = #guild_bag{id = Gid}}) ->
    case guild_lib:elem(Gid, #guild.members) of
        {ok, Members} ->
            case lists:keyfind(RoleId, #guild_member.id, Members) of
                #guild_member{post = Post} -> Post;
                _ -> {error, not_found}
            end;
        _ ->
            {error, not_found}
    end.

%% @doc 获取公会PID
-spec pid(any()) -> {ok, pid()} | {error, not_found}.
pid(Pid) when is_pid(Pid) ->
    {ok, Pid};
pid({0, _}) -> {error, not_found};
pid(GuildId) ->
    case catch ets:lookup(guild_pids, GuildId) of 
        [{_,Pid}] when is_pid(Pid) -> {ok, Pid};
        _ -> {error, not_found}
    end.

%% @doc 获取公会批定元素项
-spec elem(tuple(), pos_integer()) -> any().
elem(GuildId = {Gid, _}, Pos) when Gid > 0 ->
    try 
        case is_list(Pos) of
            true -> {ok, [ets:lookup_element(guild_list, GuildId, P) || P <- Pos]};
            _ -> {ok, ets:lookup_element(guild_list, GuildId, Pos)}
        end
    catch 
        _:_ -> undefined 
    end;
elem(_, _Pos) -> undefined.

%% @doc 查到公会 尽量使用by_id方式
-spec info(by_id | by_pid | by_name, any()) -> {ok, #guild{}} | {error, atom()}.
info(by_id, {0, _}) ->
    {error, guild_not_exists};
info(by_id, Gid = {_, _}) ->
    case ets:lookup(guild_list, Gid) of
        [Guild = #guild{}] -> {ok, Guild};
        [] -> {error, guild_not_exists};
        _ -> {error, fail}
    end;
info(by_pid, Pid) when is_pid(Pid) ->
    case ets:match_object(guild_list, #guild{pid = Pid, _ = '_'}) of
        [Guild = #guild{}] -> {ok, Guild};
        [] -> {error, guild_not_exists};
        _ -> {error, fail}
    end;
info(by_name, Gname) when is_bitstring(Gname) ->
    case ets:match_object(guild_list, #guild{name = Gname, _ = '_'}) of
        [Guild = #guild{}] -> {ok, Guild};
        [] -> {error, guild_not_exists};
        _ -> {error, fail}
    end.

%% @doc 获取一个公会会长信息
-spec get_leader(guild_id()) -> {ok, #{}} | {false,null} | {false, any()}.
get_leader(Gid) ->
    case ets:lookup(guild_leader, Gid) of 
        [{Gid, M}] -> {ok, M};
        [] -> {false, null};
        _Err -> {false, _Err} 
    end.

%% @doc 会长切换事件
-spec switch_leader(#guild{}) -> ok.
switch_leader(_G) ->
    ok.
