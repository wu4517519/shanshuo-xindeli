%%----------------------------------------------------
% 黑名单相关处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(sns_black).
-export([
    ready/1
    ,cli_list/1
    ,list/1
    ,add/2
    ,del/2
    ,is_black/2
]).
-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").

%% @doc 准备
-spec ready(#role{}) -> ok.
ready(Role) ->
    List = [RF#role_friend{face_id = util:if_true(holiday_return_new:is_return(RId) =:= ?true, FaceId * 10000, FaceId)} || RF = #role_friend{id = RId, face_id = FaceId} <- cli_list(Role)],
    sys_conn:pack_send(13330, {List}),
    ok.

%% @doc 获取黑名单列表
-spec cli_list(#role{}) -> [#role_friend{}].
cli_list(#role{id = RoleId}) ->
    L = list(RoleId),
    do_cli_list(L, []).
do_cli_list([], L) ->
    L;
do_cli_list([{_, TarRoleId} | T], L) ->
    Flag = case sys_lib:is_local(TarRoleId) of
              true->
                  ?false;
              _ ->
                  ?true
          end,
    case friend_mgr:get_role_friend(TarRoleId, Flag) of 
        {ok, RF} -> do_cli_list(T, [RF | L]);
        _ -> do_cli_list(T, L)
    end.

%% @doc 获取黑名单列表
-spec list(role_id()) -> [tuple()].
list(RoleId) ->
    case ets:lookup(sns_black_list, RoleId) of 
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 增加黑名单
-spec add(#role{}, role_id()) -> {false, bitstring()} | {ok, #role{}}.
add(#role{id = RoleId}, RoleId) ->
    {false, ?T("不能增加自己到黑名单中")};
add(Role = #role{id = RoleId}, TarRoleId) ->
    L = list(RoleId),
    Num = length(L),
    Max = 100,
    case lists:keyfind(TarRoleId, 2, L) of 
        false when Num >= Max ->
            {false, ?T("黑名单数量已达上限")};
        false ->
            Ret = case role_query:rec(by_id, TarRoleId, role_friend) of 
                      {ok, TarRF} ->
                          {ok, TarRF};
                      _ -> case friend_mgr:get_role_friend(TarRoleId, ?false) of
                               {ok, TarRF2} ->
                                   {ok, TarRF2};
                               _ ->
                                   friend_mgr:get_role_friend(TarRoleId, ?true)
                           end
                  end,
            case Ret of 
                {ok, TarRF1} ->
                    case friend_lib:is_friend(Role, TarRoleId) of 
                        true ->
                            {ok, NRole} = friend:del(Role, TarRoleId),
                            do_add(NRole, TarRF1);
                        false ->
                            do_add(Role, TarRF1)
                    end;
                _ ->
                    {false, ?T("查找不到角色信息")}
            end;
        _ ->
            {false, ?T("对方已在黑名单中")}
    end.
do_add(Role = #role{id = RoleId}, RF = #role_friend{id = TarRoleId, face_id = FaceId}) ->
    ets:delete_object(sns_black_list, {RoleId, TarRoleId}),
    dets:delete_object(sns_black_list, {RoleId, TarRoleId}),
    ets:insert(sns_black_list, {RoleId, TarRoleId}),
    dets:insert(sns_black_list, {RoleId, TarRoleId}),
    RF1 = RF#role_friend{face_id = util:if_true(holiday_return_new:is_return(TarRoleId) =:= ?true, FaceId * 10000, FaceId)},
    sys_conn:pack_send(13331, {1,[RF1]}),
    Tab = case sys_lib:is_local(TarRoleId) of
              true->
                  role_friend;
              _ ->
                  role_friend_cross
          end,
    friend_mgr:update_ets(Tab, RF, all),
    {ok, Role}.

%% @doc 删除黑名单
-spec del(#role{}, role_id()) -> {false, bitstring()} | {ok, #role{}}.
del(Role = #role{id = RoleId}, TarRoleId) ->
    ets:delete_object(sns_black_list, {RoleId, TarRoleId}),
    dets:delete_object(sns_black_list, {RoleId, TarRoleId}),
    Ret = case role_query:local_rec(by_id, TarRoleId, role_friend) of 
              {ok, TarRF} ->
                  {ok, TarRF};
              _ -> friend_mgr:get_role_friend(TarRoleId, ?false)
          end,
    case Ret of 
        {ok, TarRF1 = #role_friend{face_id = FaceId}} ->
            TarRF2 = TarRF1#role_friend{face_id = util:if_true(holiday_return_new:is_return(TarRoleId) =:= ?true, FaceId * 10000, FaceId)},
            sys_conn:pack_send(13331, {2,[TarRF2]});
        _ ->
            skip
    end,
    {ok, Role}.

%% @doc 是否黑名单
-spec is_black(role_id(), role_id()) -> true | false.
is_black(RoleId, TarRoleId) ->
    case ets:match_object(sns_black_list, {RoleId, TarRoleId}) of 
        [_] -> true;
        _ -> false 
    end.
