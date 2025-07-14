%%----------------------------------------------------
%  好友公共掊口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(friend_lib).
-export([
    is_friend/2
    ,get_friend/2
    ,local_friends/1
    ,cross_friends/1
    ,apply_friends/2
    ,pack_send_to_friends/3
]).
-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").

%% @doc 指定角色是否好友
-spec is_friend(#role{}, role_id()) -> false | true.
is_friend(#role{m_friend = #m_friend{list = List}}, Rid) ->
    lists:keyfind(Rid, #friend_tmp.fid, List) =/= false.

%% @doc 获取指定好友
-spec get_friend(#role{}, role_id()) -> false | {ok, #friend_tmp{}}.
get_friend(#role{m_friend = #m_friend{list = List}}, Rid) ->
    case lists:keyfind(Rid, #friend_tmp.fid, List) of
        Frd = #friend_tmp{} ->
            {ok, Frd};
        _ ->
            false
    end.

%% @doc 获取本地好友列表
-spec local_friends(#role{}) -> [#friend_tmp{}].
local_friends(#role{m_friend = #m_friend{list = List}}) ->
    [F || F = #friend_tmp{is_cross = ?false} <- List].

%% @doc 获取所有跨服好友好表
-spec cross_friends(#role{}) -> [#friend_tmp{}].
cross_friends(#role{m_friend = #m_friend{list = List}}) ->
    [F || F = #friend_tmp{is_cross = ?true} <- List].

%% @doc 异步调用好友
-spec apply_friends(#role{} | [#friend{}] | [#friend_tmp{}], tuple()) -> ok.
apply_friends(#role{m_friend = #m_friend{list = List}}, Mfa) ->
    apply_friends(List, Mfa);
apply_friends([I | T], Mfa) ->
    apply_friends(I, Mfa),
    apply_friends(T, Mfa);
apply_friends(#friend{fid = Fid}, Mfa) ->
    role_lib:cast(by_id, Fid, Mfa);
apply_friends(#friend_tmp{fid = Fid}, Mfa) ->
    role_lib:cast(by_id, Fid, Mfa);
apply_friends(_, _Mfa) -> ok.

%% @doc 异步调用好友
-spec pack_send_to_friends(#role{} | [#friend{}] | [#friend_tmp{}], pos_integer(), tuple()) -> ok.
pack_send_to_friends(#role{m_friend = #m_friend{list = List}}, Cmd, Data) ->
    pack_send_to_friends(List, Cmd, Data);
pack_send_to_friends([I | T], Cmd, Data) ->
    pack_send_to_friends(I, Cmd, Data),
    pack_send_to_friends(T, Cmd, Data);
pack_send_to_friends(#friend{fid = Fid}, Cmd, Data) ->
    role:pack_send(Fid, Cmd, Data);
pack_send_to_friends(#friend_tmp{fid = Fid}, Cmd, Data) ->
    role_lib:cast(Fid, Cmd, Data);
pack_send_to_friends(_, _Cmd, _Data) -> ok.
