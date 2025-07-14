%%----------------------------------------------------
%  跨服好友
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(friend_cross).
-export([
    online/2
    ,check_cross/2
]).
-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").

%% @doc 角色上下线
-spec online(#role{}, 0|1) -> ok.
online(Role, IsOnline) ->
    {ok, RF} = role_convert:do(role_friend, Role),
    CrossFriends = friend_lib:cross_friends(Role),
    NewRF = case IsOnline of
                ?false ->
                    RF#role_friend{is_online = IsOnline, login_out_time = date:unixtime()};
                _ ->
                    RF#role_friend{is_online = IsOnline}
            end,
    Fun = fun({MainSrvId, _}) ->
            cluster_lib:cast(MainSrvId, friend_mgr, update_ets, [role_friend_cross, NewRF, all])
    end,
    cluster_lib:split_srv_exec(CrossFriends, #friend_tmp.fid, Fun),
    ok.

%% @doc 判断是否可以增加跨服好友
-spec check_cross(#role{}, role_id()) -> local | cross | {false, bitstring()}.
check_cross(#role{lev = Lev}, Fid) ->
    case sys_lib:is_local(Fid) of
        true -> local;
        false when Lev < ?friend_cross_min_lev ->
            {false, ?T("等级不足，不能增加跨服好友")};
        _ -> 
            true
%%             {false, ?T("跨服好友功能未开放")}
    end.
