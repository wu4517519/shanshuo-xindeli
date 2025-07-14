%%----------------------------------------------------
%% 个人空间-留言板
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_bbs).
-export([
    login/1
    ,do_calc_point/1
    ,leave_message/3
    ,back_message/4
    ,get_message/4
    ,set_bbs_info/2
    ,del_message/2
    ,calc_bbs_info/1
    ,read_message/3
    ,push_new_msg/2
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").
-include("say.hrl").
-include("avatar.hrl").

%% @doc  登录
login(Role) ->
    role:apply(async, self(), {?MODULE, do_calc_point, []}),
    {ok, Role}.
do_calc_point(Role = #role{id = Id, m_room = #m_room{room_bbs_num = Num}}) ->
    room_bbs_mgr:role_login(Id, Num),
    {ok, Role}.

%% @doc 留言板留言
-spec leave_message(#role{}, role_id(), binary()) -> {false, binary()} | {ok, #role{}}.
leave_message(Role = #role{lev = Lev}, TarRoleId, Data) ->
    NeedLev = room_grow_data:get_const(bbs_open_limit),
    case check_can_leave(Role, TarRoleId, #{data => Data}, [set, num, data_num, black_friend, cd, sys_ban], #{}) of
        _ when Lev < NeedLev -> {false, ?T("等级不足")};
        {true, _} ->
            {NewMsg, KeyWords} = keyword:filter_return_keyword(Data),
            Len = string_util:utf8_len(Data),
            case say:do_check_speak([ad, banned, repeak], Role, #{channel => ?say_channel_room_bbs, len => Len, msg => Data}) of
                {false, Reason} ->
                    {false, Reason};
                {false, Reason, _NRole} ->
                    {false, Reason};
                {send_self, _Reason, NRole} -> %% 只回发给自己
                    ?ERR("~ts留言板留言内容有问题,Reason:~ts  内容:~ts", [NRole#role.name, _Reason, Data]),
                    notice:alert(?T("留言内容有问题")),
                    {ok, NRole};
                _ ->
                    log:chat(Role, ?say_channel_subtitle, util:fbin("对方id:~w",[TarRoleId]), Data, KeyWords),
                    BbsMsg = to_bbs_msg(Role, TarRoleId, NewMsg, 1),
                    cluster_lib:cast(element(2, TarRoleId), room_bbs_mgr, info, [{add, BbsMsg}]),
                    {ok, Role}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 留言板留言回复
-spec back_message(#role{}, role_id(), pos_integer(), binary()) -> {false, binary()} | {ok, #role{}}.
back_message(Role = #role{name = Name, lev = Lev}, TarRoleId, ToBbsId, Data) ->
    NeedLev = room_grow_data:get_const(bbs_open_limit),
    case check_can_leave(Role, TarRoleId, #{bbs_id => ToBbsId, data => Data}, [set, num, data_num, bbs_id, black_friend, cd, sys_ban], #{}) of
        _ when Lev < NeedLev -> {false, ?T("等级不足")};
        {true, #{tar_id := TarId, tar_name := TarName}} ->
            {NewMsg, KeyWords} = keyword:filter_return_keyword(Data),
            Len = string_util:utf8_len(Data),
            case say:do_check_speak([ad, banned, repeak], Role, #{channel => ?say_channel_room_bbs, len => Len, msg => Data}) of
                {false, Reason} ->
                    {false, Reason};
                {false, Reason, _NRole} ->
                    {false, Reason};
                {send_self, _Reason, NRole} -> %% 只回发给自己
                    ?ERR("~ts留言板留言回复内容有问题,Reason:~ts  内容:~ts", [Name, _Reason, Data]),
                    notice:alert(?T("留言回复内容有问题")),
                    {ok, NRole};
                _ ->
                    log:chat(Role, ?say_channel_subtitle, util:fbin("对方id:~w",[TarRoleId]), Data, KeyWords),
                    BbsMsg = to_bbs_msg(Role, TarRoleId, NewMsg, 2),
                    NBbsMsg = BbsMsg#room_bbs_message{reply_bbs_id = ToBbsId, reply_id = TarId, reply_name = TarName},
                    cluster_lib:cast(element(2, TarRoleId), room_bbs_mgr, info, [{add_back, NBbsMsg}]),
                    {ok, Role}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 获取留言板留言信息
-spec get_message(#role{}, role_id(), pos_integer(), pos_integer()) -> {false, binary()} | ok.
get_message(_Role, TarRoleId = {Rid, Sid}, Start, Num) ->
    {MaxNum, List} = room_bbs_mgr:get_message(TarRoleId, Start, Num),
    sys_conn:pack_send(25837, {?true, <<>>, Rid, Sid, Start, Num, MaxNum, List}).

%% @doc 删除留言板留言信息
-spec del_message(#role{}, pos_integer()) -> {false, binary()} | ok.
del_message(Role = #role{id = RoleId}, BbsId) ->
    ets:match_delete(room_bbs_message, #room_bbs_message{id = RoleId, bbs_id = BbsId, _ = '_'}),
    dets:match_delete(room_bbs_message, #room_bbs_message{id = RoleId, bbs_id = BbsId, _ = '_'}),
    calc_bbs_info(Role).

%% @doc 读留言板留言信息
-spec read_message(#role{}, role_id(), pos_integer()) -> {false, binary()} | ok.
read_message(Role = #role{id = RoleId}, RoleId, _BbsId) ->
    ets:match_delete(room_bbs_message_below, #room_bbs_message_below{id = RoleId, role_id = RoleId, _ = '_'}),
    dets:match_delete(room_bbs_message_below, #room_bbs_message_below{id = RoleId, role_id = RoleId, _ = '_'}),
    calc_bbs_info(Role);
read_message(Role = #role{id = RoleId}, TarRoleId, BbsId) ->
    ets:match_delete(room_bbs_message_below, #room_bbs_message_below{id = RoleId, role_id = TarRoleId, bbs_id = BbsId, _ = '_'}),
    dets:match_delete(room_bbs_message_below, #room_bbs_message_below{id = RoleId, role_id = TarRoleId, bbs_id = BbsId, _ = '_'}),
    Role.

%% @doc 获取留言板留言信息
-spec set_bbs_info(#role{}, pos_integer()) -> {false, binary()} | ok.
set_bbs_info(Role = #role{m_room = MRoom}, Type) ->
    NMRoom = MRoom#m_room{room_bbs_set = Type},
    NRole = Role#role{m_room = NMRoom},
    role_robot:sync_role(NRole),
    NRole.

%% @doc 获取留言板留言信息
-spec calc_bbs_info(#role{}) -> {false, binary()} | ok.
calc_bbs_info(Role = #role{id = RoleId, m_room = MRoom}) ->
    NMRoom = MRoom#m_room{room_bbs_num = room_bbs_mgr:get_bbs_num(RoleId)},
    Role#role{m_room = NMRoom}.

%% @doc 推送新留言
push_new_msg(Role, BbsMsg = #room_bbs_message{id = Id}) ->
    MaxNum = room_bbs_mgr:get_bbs_num(Role#role.id),
    sys_conn:pack_send(25841, {MaxNum, Id, [BbsMsg]}),
    ok.

%% 数据转换
to_bbs_msg(Role = #role{m_avatar = #m_avatar{used = AvatarId}}, TarRoleId, NewMsg, BbsType) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #room_bbs_message{
        id = TarRoleId
        ,bbs_type = BbsType
        ,msg = NewMsg
        ,time = date:unixtime()
        ,tar_id = Role#role.id
        ,face_id = Role#role.face_id
        ,avatar_id = AvatarId
        ,lev = Role#role.lev
        ,sex = Role#role.sex
        ,name = Role#role.name
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.

%% 是否可以留言
check_can_leave(_Role, _TarRoleId, _Cache, [], Maps) -> {true, Maps};
check_can_leave(Role, TarRoleId, Cache, [Atom | Other], Maps) ->
    case check_can_leave(Role, TarRoleId, Cache, Atom, Maps) of
        true -> check_can_leave(Role, TarRoleId, Cache, Other, Maps);
        {true, NMaps} -> check_can_leave(Role, TarRoleId, Cache, Other, NMaps);
        {false, Msg} -> {false, Msg}
    end;
check_can_leave(#role{id = RoleId}, RoleId, _Cache, set, _Maps) -> true;
check_can_leave(Role, TarRoleId, _Cache, set, _Maps) ->
    IsFriend = friend_lib:is_friend(Role, TarRoleId),
    case get_bbs_set_info(TarRoleId) of
        {false, Msg} -> {false, Msg};
        1 -> true;           %% 所有人可留言
        2 when IsFriend -> true;           %% 仅好友可留言
        _ -> {false, ?T("对方设置了仅好友可留言哦~")}
    end;
check_can_leave(_Role, TarRoleId, _Cache, num, _Maps) ->
    MaxNum = room_grow_data:get_const(bbs_number_limit),
    case room_bbs_mgr:get_bbs_num(TarRoleId) < MaxNum of
        true -> true;
        _ -> {false, ?T("留言板信息已满")}
    end;
check_can_leave(_Role, _TarRoleId, _Cache, cd, _Maps) ->
    Cd = room_grow_data:get_const(bbs_time_limit),
    case role_misc:check_cd_with_end_time(room_feat_badges_share, Cd * 1000) of
        true -> true;
        {false, EndTime} -> {false, util:fbin(?T("距离下次留言还剩~w秒"), [EndTime])}
    end;
check_can_leave(_Role, _TarRoleId, #{data := Data}, data_num, _Maps) ->
    MsgLen = string_util:utf8_len(Data),
    LimitNum = room_grow_data:get_const(bbs_writing_number),
    case MsgLen =< LimitNum andalso MsgLen > 0 of
        true -> true;
        _ -> {false, ?T("留言过长")}
    end;
check_can_leave(_Role, TarRoleId, #{bbs_id := BbsId}, bbs_id, Maps) ->
    case room_bbs_mgr:get_bbs_info(TarRoleId, BbsId) of
        #room_bbs_message{tar_id = TarId, name = TarName} ->
            {true, Maps#{tar_id => TarId, tar_name => TarName}};
        _ ->
            {false, ?T("该留言不存在, 无法回复")}
    end;
check_can_leave(#role{id = RoleId}, TarRoleId, _Cache, black_friend, _Maps) ->
    case cluster_lib:call(element(2, TarRoleId), sns_black, is_black, [TarRoleId, RoleId]) of
        false ->
            true;
        _ ->
            {false, ?T("对方好像不欢迎你留言呢")}
    end;
check_can_leave(_Role, _TarRoleId, _Cache, sys_ban, _Maps) ->
    case sys_env:get(sys_ban_rename, false) of
        true ->
            {false, ?T("功能维护中，暂时关闭，请谅解")};
        _ ->
            true
    end;
check_can_leave(_Role, _TarRoleId, Cache, Atom, Maps) ->
    ?ERR("留言板回复验证存在未处理的验证数据:~w", [{Cache, Atom, Maps}]),
    {false, ?T("参数错误")}.

%% 获取设置信息
get_bbs_set_info(TarRoleId) ->
    NeedLev = room_grow_data:get_const(bbs_open_limit),
    case role_robot:get_role(TarRoleId) of
        {ok, #role_robot{lev = Lev}} when Lev < NeedLev -> {false, ?T("对方等级不足，未开启留言功能")};
        {ok, #role_robot{room_bbs_set = Set}} -> Set;
        _ ->
            {false, ?T("找不到该玩家信息")}
    end.
