%%----------------------------------------------------
% 好友RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(sns_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").
-include("var.hrl").
-include("role_online.hrl").

%% 获取好友信息
handle(13300, {}, Role = #role{id = RoleId, m_friend = #m_friend{list = List}}) ->
    {PresentCount, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    DrawAll = ?friend_draw_count,
    ?DEBUG("好友ets列表:~w", [friend_mgr:list_friends(RoleId)]),
    {reply, {PresentCount, DrawCount, DrawAll, List}};

%% 增加好友请求
handle(13303, {Rid, SrvId}, Role) ->
    case friend:req_add(Role, {Rid, SrvId}) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, Msg} ->
            {reply, {?true, Msg}};
        {ok, Msg, NRole} ->
            {reply, {?true, Msg}, NRole}
    end;

%% B回复A加好友申请
handle(13305, {Rid, SrvId, Agree}, Role) ->
    case friend:reply_add(Role, {Rid, SrvId}, Agree) of 
        {false, Reason} ->
            {reply, {Rid, SrvId, ?false, Reason}};
        {ok, NRole} ->
            {reply, {Rid, SrvId, ?true, <<>>}, NRole};
        ok ->
            {reply, {Rid, SrvId, ?true, <<>>}}
    end;

%% 批量增加好友
handle(13306, {Ids}, Role) ->
    {ok, NRole} = friend:batch_req_add(Role, Ids),
    {reply, {?true, ?T("请求已发送，请耐心等待")}, NRole};

%% 删除好友
handle(13307, {Rid, SrvId}, Role) ->
    case friend:del(Role, {Rid, SrvId}) of 
        {false, Reason} ->
            {reply, {?false, Reason, Rid, SrvId}};
        {ok, NRole} ->
            {reply, {?true, ?T("删除成功"), Rid, SrvId}, NRole}
    end;

%% 批量增加好友
handle(13309, {Ids}, Role) ->
    {ok, NRole, DelIds} = friend:batch_del(Role, Ids),
    {reply, {DelIds}, NRole};

%% 获取好友申请列表
handle(13311, {}, _Role) ->
    {reply, {util:get(friend_req_list, [])}};

%% 一键清空好友申请列表
handle(13312, {}, _Role) ->
    erase(friend_req_list),
    {reply, {?true, <<>>}};

%% 查找角色
handle(13314, {Name}, _Role) ->
    case role_misc:check_cd(rpc_13314,1000) of
        true ->
            List = role_query:search_name(Name, 10, 1, 200),
            List1 = [RoleOnline#role_online{face_id = util:if_true(holiday_return_new:is_return(RoleId) =:= ?true, FaceId * 10000, FaceId)} || RoleOnline = #role_online{id = RoleId, face_id = FaceId} <- List],
            {reply, {List1}};
        _ -> 
            ok 
    end;

%% 好友体力赠送
handle(13316, {Rid, SrvId, Type}, Role) ->
    case friend:present(Role, {Rid, SrvId}, Type) of
        {ok, NRole, Present, Draw} ->
            {PresentCount, DrawCount} = var:get_var(NRole, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
            {reply, {Rid, SrvId, PresentCount, DrawCount, ?true, <<>>, Type, Present, Draw}, NRole};
        {false, Reason} ->
            {PresentCount, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
            {reply, {Rid, SrvId, PresentCount, DrawCount, ?false, Reason, Type, 0, 0}}
    end;

%% 一键赠送
handle(13317, {Type, Ids}, Role = #role{m_friend = #m_friend{list = FL}}) ->
    NewIds = case Type of
                 ?friend_present ->
                     FL1 = [FT || FT = #friend_tmp{is_present = 0} <- FL],
                     FL2 = util:keys_sort([#friend_tmp.login_time, #friend_tmp.is_fanse], FL1), %% 优先给关注的人发友情点
                     Ids1 = [Fid || #friend_tmp{fid = Fid} <- FL2],
                     {PresentCount, _} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
                     {Ids2, _} = list_util:split(PresentCount, Ids1),
                     Ids2;
                 _ -> Ids
             end,
    case friend:batch_present(Role, NewIds, Type) of
        {ok, <<>>, List, NRole} ->
            {reply, {?true, <<>>, Type, List}, NRole};
        {false, Reason, List, NRole} ->
            {reply, {?false, Reason, Type, List}, NRole}
    end;

%% 获取好友推存
handle(13320, {}, Role) ->
    case role_misc:check_cd(rpc_13320,1000) of
        true ->
            List = friend:search_list(Role),
            List1= [RoleOnline#role_online{face_id = util:if_true(holiday_return_new:is_return(RoleId) =:= ?true, FaceId * 10000, FaceId)} || RoleOnline = #role_online{id = RoleId, face_id = FaceId} <- List],
            {reply, {List1}};
        _ ->
            ok
    end;

%% 获取黑名单列表信息
handle(13330, {}, Role) ->
    List = sns_black:cli_list(Role),
    List1= [RoleFriend#role_friend{face_id = util:if_true(holiday_return_new:is_return(RoleId) =:= ?true, FaceId * 10000, FaceId)} || RoleFriend = #role_friend{id = RoleId, face_id = FaceId} <- List],
    {reply, {List1}};

%% 增加黑名单
handle(13332, {Rid, SrvId}, Role) ->
    case sns_black:add(Role, {Rid, SrvId}) of 
        {false, Reason} -> {reply, {?false, Reason, Rid, SrvId}};
        {ok, NRole} -> {reply, {?true, ?T("添加成功"), Rid, SrvId}, NRole}
    end;

%% 删除黑名单
handle(13333, {Rid, SrvId}, Role) ->
    case sns_black:del(Role, {Rid, SrvId}) of 
        {false, Reason} -> {reply, {?false, Reason, Rid, SrvId}};
        {ok, NRole} -> {reply, {?true, <<>>, Rid, SrvId}, NRole}
    end;

%% 一键同意好友申请
handle(13334, {Ids}, Role) ->
    {ok, NRole, DelIds} = friend:batch_add(Role, Ids),
    {reply, {DelIds}, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
