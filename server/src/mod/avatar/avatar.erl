%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 头像框
%%% @end
%%% Created : 13 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(avatar).

%% API
-export([
         init/0
         ,login/1
         ,frames/1
         ,use/2
         ,activate/2
         ,arena_elite_activate/3
         ,add/2
         ,add/3
         ,check/1
         ,del/2
         ,init_frame/1
         ,make_avatar/4
         ,set_timer/1
         ,sync/1
         ,update/3
         ,log/4
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("avatar.hrl").
-include("profile.hrl").
-include("log.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================

-export([gm_activate/2]).

%% @doc 激活并使用头像框
gm_activate(Role, #{base_id := BaseId}) ->
    case avatar_data:get(BaseId) of
        Data = #avatar_frame_data{} ->
            Add = make_avatar_profile_add(BaseId, #{}),
            case make_avatar(Role, Add, Data) of
                {ok, Frame, RplFrame} ->
                    NRole = update(Role, Frame, RplFrame),
                    SetRole = set_timer(NRole, Frame),
                    NewRole = update_attr(SetRole, Data),
                    push_frame(NewRole, Frame),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("无法激活未知的头像框")}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_avatar{}.
init() ->
    BaseId = avatar_data:const(default_avatar),
    case init_frame(BaseId) of
        {ok, Frame} ->
            #m_avatar{used = BaseId, frames = [Frame]};
        _ ->
            #m_avatar{}
    end.

%% @doc 登录，放在profile模块调用
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    OverRole = overdue(Role),
    {ok, set_timer(OverRole)}.

%% @doc 删除头像框
-spec del(#role{}, BaseId :: integer()) -> {ok, #role{}} | {false, Msg :: binary()}.
del(Role = #role{m_avatar = MAvatar = #m_avatar{frames = Frames, used = Used}}, BaseId) ->
    case BaseId =/= avatar_data:const(default_avatar) of
        true ->
            NewFrames = [#avatar_frame{base_id = UseBaseId} | _] = lists:keydelete(BaseId, #avatar_frame.base_id, Frames),
            NRole = case Used =:= BaseId of
                        false ->
                            NewMAvatar = MAvatar#m_avatar{frames = NewFrames},
                            Role#role{m_avatar = NewMAvatar};
                        true ->
                            NewMAvatar = MAvatar#m_avatar{frames = NewFrames, used = UseBaseId},
                            UseRole = Role#role{m_avatar = NewMAvatar},
                            sync(UseRole),
                            UseRole
                    end,
            NewRole = profile_attr:update(NRole),
            {ok, set_timer(NewRole)};
        false ->
            {false, ?T("不能删除默认头像框")}
    end.

%% @doc 头像框列表
-spec frames(#role{}) -> [#avatar_frame{}].
frames(#role{m_avatar = #m_avatar{frames = Frames}}) ->
    Frames.

%% @doc 使用头像框
-spec use(#role{}, BaseId :: integer()) -> {ok, #role{}} | {false, Msg :: binary()}.
use(#role{m_avatar = #m_avatar{used = BaseId}}, BaseId) ->
    {false, ?T("当前正在使用此头像框")};
use(Role = #role{m_avatar = MAvatar = #m_avatar{frames = Frames}}, BaseId) ->
    case lists:keyfind(BaseId, #avatar_frame.base_id, Frames) of
        #avatar_frame{base_id = BaseId} ->
            NewMAvatar = MAvatar#m_avatar{used = BaseId},
            NewRole = Role#role{m_avatar = NewMAvatar},
            sync(NewRole),
            {ok, NewRole};
        _ ->
            {false, ?T("您还未激活此头像框")}
    end.

%% @doc 激活头像框
-spec activate(#role{}, Args :: map()) -> {ok, #role{}} | {false, Msg :: binary()}.
activate(Role, #{base_id := BaseId}) ->
    case avatar_data:get(BaseId) of
        Data = #avatar_frame_data{is_panel = ?true, loss = LossCfg = [_ | _]} ->
            Loss = format:val_to_loss(LossCfg, del_avatar),
            case role_gain:do(Role, Loss) of
                {ok, LossRole} ->
                    Add = make_avatar_profile_add(BaseId, #{}),
                    case make_avatar(Role, Add, Data) of
                        {ok, Frame, RplFrame} ->
                            NRole = update(LossRole, Frame, RplFrame),
                            TimerRole = set_timer(NRole, Frame),
                            NewRole = update_attr(TimerRole, Data),
                            push_frame(NewRole, Frame),
                            log(NewRole, Role, Frame, RplFrame, #{log_title => ?T("激活"), gl => Loss}),
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]激活头像框失败:~w", [Role#role.name, Err]),
                    {false, ?T("道具不足，无法激活")}
            end;
        #avatar_frame_data{} ->
            {false, ?T("活动头像框，获得时自动激活")};
        _ ->
            {false, ?T("无法激活未知的头像框")}
    end.

%% 精英赛激活头像框
-spec arena_elite_activate(#role{}, pos_integer(), pos_integer()) -> #role{}.
arena_elite_activate(Role = #role{m_avatar = #m_avatar{frames = List}}, Lev, EndTime) ->
    case arena_elite_data:get_avatar_id(Lev) of
        BaseId when BaseId =/= 0 ->
            case avatar_data:get(BaseId) of
                Data = #avatar_frame_data{} ->
                    case lists:keyfind(BaseId, #avatar_frame.base_id, List) of
                        #avatar_frame{expire_time = EndTime} ->
                            Role;
                        _ ->
                            Date = date:seconds_to_datetime(EndTime),
                            NewData = Data#avatar_frame_data{expire_type = ?item_expire_enddate, expire_time = Date},
                            Add = make_avatar_profile_add(BaseId, #{}),
                            case make_avatar(Role, Add, NewData) of
                                {ok, Frame, RplFrame} ->
                                    NRole = update(Role, Frame, RplFrame),
                                    TimerRole = set_timer(NRole, Frame),
                                    NewRole = update_attr(TimerRole, NewData),
                                    push_frame(NewRole, Frame),
                                    log(NewRole, Role, Frame, RplFrame, #{log_title => ?T("激活"), gl => []}),
                                    NewRole;
                                {false, Msg} ->
                                    ?ERR("[~ts]激活精英赛头像框失败:~w ~w ~w", [Role#role.name, Lev, BaseId, Msg]),
                                    Role
                            end
                    end;
                _ ->
                    ?ERR("[~ts]激活精英赛头像框失败:~w ~w", [Role#role.name, Lev, BaseId]),
                    Role
            end;
        _ -> Role
    end.

%% @doc 更新头像框
-spec update(#role{}, Frame :: #avatar_frame{}, RplFrame :: #avatar_frame{} | undefined) -> #role{}.
update(Role = #role{m_avatar = MAvatar = #m_avatar{frames = Frames, used = UseBaseId}}, NewFrame = #avatar_frame{base_id = BaseId}, RplFrame) ->
    {NewFrames, RplBaseId} = case RplFrame of
                                 #avatar_frame{base_id = RplBid} ->
                                     DelFrames = lists:keydelete(RplBid, #avatar_frame.base_id, Frames),
                                     {lists:keystore(BaseId, #avatar_frame.base_id, DelFrames, NewFrame), RplBid};
                                 _ ->
                                     {lists:keystore(BaseId, #avatar_frame.base_id, Frames, NewFrame), 0}
                             end,
    NewMAvatar = case UseBaseId =:= RplBaseId of
                     false -> MAvatar#m_avatar{frames = NewFrames};
                     _ -> MAvatar#m_avatar{frames = NewFrames, used = BaseId}
                 end,
    Role#role{m_avatar = NewMAvatar}.

%% @doc 添加头像框
-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer()) -> ok | {ok, #role{}} | {false, binary()}.
add(RoleOrId, Bid) ->
    add(RoleOrId, Bid, #{}).

-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer(), Ext :: map()) -> ok | {ok, #role{}} | {false, binary()}.
add(Role = #role{}, Bid, Ext) ->
    ProfileAdd = make_avatar_profile_add(Bid, Ext),
    case avatar_data:get(Bid) of
        Data = #avatar_frame_data{} ->
            case make_avatar(Role, ProfileAdd, Data) of
                {ok, NewFrame, RplFrame} ->
                    NRole = update(Role, NewFrame, RplFrame),
                    NewRole = update_attr(NRole, Data),
                    log(NewRole, Role, NewFrame, RplFrame),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的头像框Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的头像框")}
    end;
add(RoleId = {_Rid, _SrvId}, Bid, Ext) ->
    profile_mgr:async_add(RoleId, avatar, Bid, Ext).

%% @doc 过期检查
-spec check(#role{}) -> {ok, #role{}}.
check(Role) ->
    NRole = overdue(Role),
    NewRole = profile_attr:update(NRole),
    sync(Role, NewRole),
    {ok, set_timer(NewRole)}.

%% @doc 设置过期检查
-spec set_timer(#role{}) -> #role{}.
set_timer(Role = #role{m_avatar = #m_avatar{frames = L}}) ->
    Now = date:unixtime(),
    case [ExpireTime - Now || #avatar_frame{expire_time = ExpireTime} <- L, ExpireTime > 0] of
        [] -> Role;
        TL ->
            T = max(1, lists:min(TL)),
            role_timer:set(#timer{id = avatar_check_timer, timeout = T * 1000, m = ?MODULE, f = check, a = []}, Role)
    end.
set_timer(Role, #avatar_frame{base_id = BaseId}) ->
    case avatar_data:get(BaseId) of
        #avatar_frame_data{expire_type = ?item_expire_null} -> Role;
        _ -> set_timer(Role)
    end;
set_timer(Role, _AvatarFrame) ->
    set_timer(Role).

%% @doc 同步头像框变化
-spec sync(#role{}) -> ok.
sync(NewRole = #role{id = Id, m_avatar = #m_avatar{used = UsedId}}) ->
    friend:save_info(NewRole),
    guild_member:update(NewRole, sync),
    role_lib:push_base_info(NewRole),
    arena_mgr:sync_role(NewRole, all),
    sky_ladder_mgr:sync_role(NewRole, all),
    rank_listener:update_val(avatar, Id, UsedId),
    ok.
sync(#role{m_avatar = #m_avatar{used = Used}}, #role{m_avatar = #m_avatar{used = Used}}) ->
    ok;
sync(_Role, NewRole) ->
    sync(NewRole).

%% @doc 初始化头像框数据
-spec init_frame(#avatar_frame_data{} | pos_integer()) -> {ok, #avatar_frame{}} | {false, binary()}.
init_frame(#avatar_frame_data{base_id = BaseId, expire_type = ExpireType, expire_time = ExpireTime}) ->
    {_NewExpireType, NewExpireTime} = item:make_expire(BaseId, ExpireType, ExpireTime),
    {ok, #avatar_frame{base_id = BaseId, expire_time = NewExpireTime}};
init_frame(BaseId) ->
    case avatar_data:get(BaseId) of
        Data = #avatar_frame_data{} ->
            init_frame(Data);
        _ ->
            {false, ?T("无法初始化未知的头像框")}
    end.

%% @doc 称号日志
-spec log(NRole :: #role{}, Role :: #role{}, Frame :: #avatar_frame{}, RplFrame :: #avatar_frame{}) -> ok.
log(NRole, Role, Frame, RplFrame) ->
    log(NRole, Role, Frame, RplFrame, #{}).
log(NRole, Role, #avatar_frame{base_id = BaseId, expire_time = ExpireTime}, RplFrame, LogData) ->
    LogTitle = maps:get(log_title, LogData, ?T("获得")),
    GL = maps:get(gl, LogData, []),
    LogMsg = case RplFrame of
                 #avatar_frame{base_id = RplBaseId, expire_time = RplExpireTime} ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w,RplBid:~w,RplExpire:~w"), [LogTitle, BaseId, ExpireTime, RplBaseId, RplExpireTime]);
                 _ ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w"), [LogTitle, BaseId, ExpireTime])
             end,
    log:save(log_profile, {GL, Role, NRole, ?log_avatar, LogMsg}),
    ok.

%% @doc 构建头像框
-spec make_avatar(#role{}, Add :: #profile_add{}, Data :: #avatar_frame_data{}) -> {ok, #avatar_frame{}, #avatar_frame{} | undefined} | {false, Msg :: binary()}.
make_avatar(Role, ProfileAdd, AddData) ->
    make_avatar(Role, ProfileAdd, AddData, #{}).

-spec make_avatar(#role{}, Add :: #profile_add{}, Data :: #avatar_frame_data{}, Opt :: map()) -> {ok, #avatar_frame{}, #avatar_frame{} | undefined} | {false, Msg :: binary()}.
make_avatar(Role = #role{m_avatar = #m_avatar{frames = Frames}}, ProfileAdd, AddData = #avatar_frame_data{group = Group}, Opt) ->
    case same_group(Frames, Group) of
        {ok, _RplFrame, #avatar_frame_data{expire_type = ?item_expire_null}} ->
            {false, ?T("已激活该永久性的头像框，无需再次激活")};
        {ok, RplFrame, _Data} ->
            make_avatar(Role, ProfileAdd, AddData, RplFrame, Opt);
        false ->
            make_avatar(Role, ProfileAdd, AddData, undefined, Opt)
    end.
%% @doc 构建头像框
make_avatar(Role, Add, AddData = #avatar_frame_data{base_id = Bid, overlap = Overlap, expire_type = AddExpireType}, RplAvatarFrame, _Opt) ->
    case init_frame(AddData) of
        {ok, AddAvatarFrame = #avatar_frame{expire_time = ExpireTime}} ->
            case AddExpireType =:= ?item_expire_null of
                false ->                        % 根据时效类型，处理过期时间
                    case {Overlap, RplAvatarFrame} of
                        {?profile_overlap_acc, #avatar_frame{expire_time = OldExpireTime}} -> % 累加
                            NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                            {ok, AddAvatarFrame#avatar_frame{expire_time = NewTime}, RplAvatarFrame};
                        {?profile_overlap_cover, #avatar_frame{expire_time = OldExpireTime}} -> % 覆盖
                            case ExpireTime > OldExpireTime of
                                true ->
                                    NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                                    {ok, AddAvatarFrame#avatar_frame{expire_time = NewTime}, RplAvatarFrame};
                                false ->
                                    {false, ?T("当前头像框时间更长，无需再次激活")}
                            end;
                        {_, undefined} ->       % 没有同组头像框，新增头像框
                            Now = date:unixtime(),
                            ElapseTime = elapse_time(Add, Now),
                            NewTime = ExpireTime - ElapseTime,
                            case NewTime > Now of
                                true ->
                                    {ok, AddAvatarFrame#avatar_frame{expire_time = NewTime}, RplAvatarFrame};
                                false ->
                                    ?INFO("[~ts]头像框已过期Bid:~w, ExTime:~w, Now:~w", [Role#role.name, Bid, ExpireTime, Now]),
                                    {false, ?T("头像框已过期")}
                            end;
                        {_, #avatar_frame{base_id = Bid}} ->
                            {false, ?T("无法替换相同的头像框")};
                        Unknow ->
                            ?ERR("[~ts]更新头像框失败[bid:~w][Err:~w]", [Role#role.name, Bid, Unknow]),
                            {false, ?T("未处理的头像框时效")}
                    end;
                true ->                         % 永久类型，直接替换/新增
                    {ok, AddAvatarFrame, RplAvatarFrame}
            end;
        Err ->
            ?ERR("[~ts]更新头像框初始化失败[bid:~w][Err:~w]", [Role#role.name, Bid, Err]),
            {false, ?T("无法创建头像框")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% 过期处理
overdue(Role = #role{m_avatar = MAvatar = #m_avatar{used = BaseId, frames = Frames}}) ->
    Now = date:unixtime(),
    NewFrames = [Frame || Frame = #avatar_frame{expire_time = ExpireTime} <- Frames, (ExpireTime =:= 0 orelse ExpireTime > Now)],
    NewBaseId = case lists:keyfind(BaseId, #avatar_frame.base_id, NewFrames) of
                    false ->
                        case NewFrames of
                            [#avatar_frame{base_id = NextBaseId} | _] ->
                                NextBaseId;
                            _ -> 0
                        end;
                    _ -> BaseId
                end,
    NewMAvatar = MAvatar#m_avatar{used = NewBaseId, frames = NewFrames},
    Role#role{m_avatar = NewMAvatar}.

%% @doc 推送激活头像框数据
push_frame(Role, Frame) ->
    role:pack_send(Role, 21503, {[Frame]}),
    ok.

%% @doc 计算过期时间
calc_expire_time(?profile_overlap_acc, OldExpireTime, ExpireTime, Add) ->
    Now = date:unixtime(),
    ElapseTime = elapse_time(Add, Now),
    OldExpireTime + max(ExpireTime - ElapseTime - Now, 0);
calc_expire_time(?profile_overlap_cover, OldExpireTime, ExpireTime, Add) ->
    Now = date:unixtime(),
    ElapseTime = elapse_time(Add, Now),
    max(ExpireTime - ElapseTime, OldExpireTime).

%% @doc 消耗的时间
elapse_time(#profile_add{ext = Ext}, Now) ->
    StartTime = maps:get(start_time, Ext, 0),
    case StartTime > 0 of
        true ->
            Now - StartTime;
        false ->
            0
    end.

%% @doc 同组
same_group([], _Group) -> false;
same_group([Avatar = #avatar_frame{base_id = BaseId} | Rest], Group) ->
    case avatar_data:get(BaseId) of
        Data = #avatar_frame_data{group = Group} ->
            {ok, Avatar, Data};
        _ ->
            same_group(Rest, Group)
    end.

%% @doc 创建头像框个性设置添加格式
make_avatar_profile_add(Bid, Ext) ->
    profile:make_profile_add(?MODULE, Bid, Ext).

%% @doc 更新属性
update_attr(Role, #avatar_frame_data{attr = Attr}) ->
    case Attr of
        [_ | _] -> profile_attr:update(Role);
        _ -> Role
    end.
