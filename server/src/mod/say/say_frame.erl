%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 聊天框
%%% @end
%%% Created : 13 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(say_frame).

%% API
-export([
         init/0
         ,info/1
         ,use/2
         ,activate/2
         ,add/2
         ,add/3
         ,check/1
         ,login/1
         ,set_timer/1
         ,make_say_frame/4
         ,del/2
         ,init_frame/1
         ,update/3
         ,log/4
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("say.hrl").
-include("profile.hrl").
-include("log.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================

-export([gm_activate/2]).

%% @doc 激活并使用聊天框
gm_activate(Role, #{base_id := BaseId}) ->
    case say_data:get(BaseId) of
        Data = #say_frame_data{} ->
            Add = make_say_frame_profile_add(BaseId, #{}),
            case make_say_frame(Role, Add, Data) of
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
            {false, ?T("无法激活未知的聊天框")}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_say{}.
init() ->
    BaseId = say_data:const(default_bubble),
    case init_frame(BaseId) of
        {ok, Frame} ->
            #m_say{used = BaseId, frames = [Frame]};
        _ ->
            #m_say{}
    end.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    OverRole = overdue(Role),
    {ok, set_timer(OverRole)}.

%% @doc 删除聊天框
-spec del(#role{}, BaseId :: pos_integer()) -> {ok, #role{}} | {false, binary()}.
del(Role = #role{m_say = MSay = #m_say{frames = Frames, used = Used}}, BaseId) ->
    case BaseId =/= say_data:const(default_bubble) of
        true ->
            NewFrames = [#say_frame{base_id = UseBaseId} | _] = lists:keydelete(BaseId, #say_frame.base_id, Frames),
            NRole = case Used =:= BaseId of
                        false ->
                            NewMSay = MSay#m_say{frames = NewFrames},
                            Role#role{m_say = NewMSay};
                        true ->
                            NewMSay = MSay#m_say{frames = NewFrames, used = UseBaseId},
                            Role#role{m_say = NewMSay}
                    end,
            NewRole = profile_attr:update(NRole),
            {ok, set_timer(NewRole)};
        false ->
            {false, ?T("不能删除默认聊天框")}
    end.

%% @doc 聊天框信息
-spec info(#role{}) -> {ok, SayFrameBid :: pos_integer(), Frames :: list()}.
info(#role{m_say = #m_say{frames = Frames, used = SayFrameBid}}) ->
    {ok, SayFrameBid, Frames}.

%% @doc 使用聊天框
-spec use(#role{}, BaseId :: integer()) -> {ok, #role{}} | {false, binary()}.
use(#role{m_say = #m_say{used = BaseId}}, BaseId) ->
    {false, ?T("当前正在使用此聊天框")};
use(Role = #role{m_say = MSay = #m_say{frames = Frames}}, BaseId) ->
    case lists:keyfind(BaseId, #say_frame.base_id, Frames) of
        #say_frame{base_id = BaseId} ->
            NewMSay = MSay#m_say{used = BaseId},
            NewRole = Role#role{m_say = NewMSay},
            push_used_frame(NewRole),
            {ok, NewRole};
        _ ->
            {false, ?T("您还未激活此聊天框")}
    end.

%% @doc 激活聊天框
-spec activate(#role{}, map()) -> {ok, #role{}} | {false, binary()}.
activate(Role, #{base_id := BaseId}) ->
    case say_data:get(BaseId) of
        Data = #say_frame_data{is_panel = ?true, loss = LossCfg = [_ | _]} ->
            Loss = format:val_to_loss(LossCfg, del_say),
            case role_gain:do(Role, Loss) of
                {ok, LossRole} ->
                    Add = profile:make_profile_add(Role, BaseId, #{}),
                    case make_say_frame(Role, Add, Data) of
                        {ok, NewFrame, RplFrame} ->
                            NRole = update(LossRole, NewFrame, RplFrame),
                            TimerRole = set_timer(NRole, NewFrame),
                            NewRole = update_attr(TimerRole, Data),
                            push_frame(NewRole, NewFrame),
                            log(NewRole, Role, NewFrame, RplFrame, #{log_title => ?T("激活"), gl => Loss}),
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]激活聊天框失败:~w", [Role#role.name, Err]),
                    {false, ?T("道具不足，无法激活")}
            end;
        #say_frame_data{} ->
            {false, ?T("活动聊天框，获得时自动激活")};
        _ ->
            {false, ?T("无法激活未知的聊天框")}
    end.

%% @doc 更新聊天框
-spec update(#role{}, NSayFrame :: #say_frame{}, RplSayFrame :: #say_frame{} | undefined) -> #role{}.
update(Role = #role{m_say = MSay = #m_say{frames = Frames, used = UseBaseId}}, NewFrame = #say_frame{base_id = BaseId}, RplFrame) ->
    {NewFrames, RplBaseId} = case RplFrame of
                                 #say_frame{base_id = RplBid} ->
                                     DelFrames = lists:keydelete(RplBid, #say_frame.base_id, Frames),
                                     {lists:keystore(BaseId, #say_frame.base_id, DelFrames, NewFrame), RplBid};
                                 _ ->
                                     {lists:keystore(BaseId, #say_frame.base_id, Frames, NewFrame), 0}
                             end,
    NewMSay = case UseBaseId =:= RplBaseId of
                  false -> MSay#m_say{frames = NewFrames};
                  _ -> MSay#m_say{frames = NewFrames, used = BaseId}
              end,
    Role#role{m_say = NewMSay}.

%% @doc 添加聊天框
-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer()) -> ok | {ok, #role{}} | {false, binary()}.
add(RoleOrId, Bid) ->
    add(RoleOrId, Bid, #{}).

-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer(), Ext :: map()) -> ok | {ok, #role{}} | {false, binary()}.
add(Role = #role{}, Bid, Ext) ->
    ProfileAdd = make_say_frame_profile_add(Bid, Ext),
    case say_data:get(Bid) of
        Data = #say_frame_data{} ->
            case make_say_frame(Role, ProfileAdd, Data) of
                {ok, NewFrame, RplFrame} ->
                    NRole = update(Role, NewFrame, RplFrame),
                    NewRole = update_attr(NRole, Data),
                    log(NewRole, Role, NewFrame, RplFrame),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的聊天框Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的聊天框")}
    end;
add(RoleId = {_Rid, _SrvId}, Bid, Ext) ->
    profile_mgr:async_add(RoleId, say_frame, Bid, Ext).

%% @doc 过期检查
-spec check(#role{}) -> {ok, #role{}}.
check(Role) ->
    NRole = overdue(Role),
    NewRole = profile_attr:update(NRole),
    {ok, set_timer(NewRole)}.

%% @doc 初始化聊天框数据
-spec init_frame(#say_frame_data{} | pos_integer()) -> {ok, #say_frame{}} | {false, binary()}.
init_frame(#say_frame_data{base_id = BaseId, expire_type = ExpireType, expire_time = ExpireTime}) ->
    {_NewExpireType, NewExpireTime} = item:make_expire(BaseId, ExpireType, ExpireTime),
    {ok, #say_frame{base_id = BaseId, expire_time = NewExpireTime}};
init_frame(BaseId) ->
    case say_data:get(BaseId) of
        Data = #say_frame_data{} ->
            init_frame(Data);
        _ ->
            {false, ?T("无法初始化未知的聊天框")}
    end.

%% @doc 设置过期检查
-spec set_timer(#role{}) -> #role{}.
set_timer(Role = #role{m_say = #m_say{frames = L}}) ->
    Now = date:unixtime(),
    case [ExpireTime - Now || #say_frame{expire_time = ExpireTime} <- L, ExpireTime > 0] of
        [] -> Role;
        TL ->
            T = max(1, lists:min(TL)),
            role_timer:set(#timer{id = say_frame_check_timer, timeout = T * 1000, m = ?MODULE, f = check, a = []}, Role)
    end.
set_timer(Role, #say_frame{base_id = BaseId}) ->
    case say_frame_data:get(BaseId) of
        #say_frame_data{expire_type = ?item_expire_null} -> Role;
        _ -> set_timer(Role)
    end;
set_timer(Role, _SayFrame) ->
    set_timer(Role).

%% @doc 称号日志
-spec log(NRole :: #role{}, Role :: #role{}, Frame :: #say_frame{}, RplFrame :: #say_frame{}) -> ok.
log(NRole, Role, Frame, RplFrame) ->
    log(NRole, Role, Frame, RplFrame, #{}).
log(NRole, Role, #say_frame{base_id = BaseId, expire_time = ExpireTime}, RplFrame, LogData) ->
    LogTitle = maps:get(log_title, LogData, ?T("获得")),
    GL = maps:get(gl, LogData, []),
    LogMsg = case RplFrame of
                 #say_frame{base_id = RplBaseId, expire_time = RplExpireTime} ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w,RplBid:~w,RplExpire:~w"), [LogTitle, BaseId, ExpireTime, RplBaseId, RplExpireTime]);
                 _ ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w"), [LogTitle, BaseId, ExpireTime])
             end,
    log:save(log_profile, {GL, Role, NRole, ?log_say_frame, LogMsg}),
    ok.

%% @doc 构建聊天框
-spec make_say_frame(#role{}, Add :: #profile_add{}, Data :: #say_frame_data{}) -> {ok, #say_frame{}, #say_frame{} | undefined} | {false, Msg :: binary()}.
make_say_frame(Role, ProfileAdd, AddData) ->
    make_say_frame(Role, ProfileAdd, AddData, #{}).

-spec make_say_frame(#role{}, Add :: #profile_add{}, Data :: #say_frame_data{}, Opt :: map()) -> {ok, #say_frame{}, #say_frame{} | undefined} | {false, Msg :: binary()}.
make_say_frame(Role = #role{m_say= #m_say{frames = Frames}}, Add, AddData = #say_frame_data{group = Group}, Opt) ->
    case same_group(Frames, Group) of
        {ok, _RplSayFrame, #say_frame_data{expire_type = ?item_expire_null}} ->
            {false, ?T("已激活该永久性的聊天框，无需再次激活")};
        {ok, RplSayFrame, _Data} ->
            make_say_frame(Role, Add, AddData, RplSayFrame, Opt);
        false ->
            make_say_frame(Role, Add, AddData, undefined, Opt)
    end.
make_say_frame(Role, Add, AddData = #say_frame_data{base_id = Bid, overlap = Overlap, expire_type = AddExpireType}, RplSayFrame, _Opt) ->
    case init_frame(AddData) of
        {ok, AddSayFrame = #say_frame{expire_time = ExpireTime}} ->
            case AddExpireType =:= ?item_expire_null of
                false ->                        % 根据时效类型，处理过期时间
                    case {Overlap, RplSayFrame} of
                        {?profile_overlap_acc, #say_frame{expire_time = OldExpireTime}} -> % 累加
                            NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                            {ok, AddSayFrame#say_frame{expire_time = NewTime}, RplSayFrame};
                        {?profile_overlap_cover, #say_frame{expire_time = OldExpireTime}} -> % 覆盖
                            case ExpireTime > OldExpireTime of
                                true ->
                                    NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                                    {ok, AddSayFrame#say_frame{expire_time = NewTime}, RplSayFrame};
                                false ->
                                    {false, ?T("当前聊天框时间更长，无需再次激活")}
                            end;
                        {_, undefined} ->       % 没有同组聊天框，新增聊天框
                            Now = date:unixtime(),
                            ElapseTime = elapse_time(Add, Now),
                            NewTime = ExpireTime - ElapseTime,
                            case NewTime > Now of
                                true ->
                                    {ok, AddSayFrame#say_frame{expire_time = NewTime}, RplSayFrame};
                                false ->
                                    ?INFO("[~ts]聊天框已过期Bid:~w, ExTime:~w, Now:~w", [Role#role.name, Bid, ExpireTime, Now]),
                                    {false, ?T("聊天框已过期")}
                            end;
                        {_, #say_frame{base_id = Bid}} ->
                            {false, ?T("无法替换相同的聊天框")};
                        Unknow ->
                            ?ERR("[~ts]更新聊天框失败[bid:~w][Err:~w]", [Role#role.name, Bid, Unknow]),
                            {false, ?T("未处理的聊天框时效")}
                    end;
                true ->                         % 永久类型，直接替换/新增
                    {ok, AddSayFrame, RplSayFrame}
            end;
        Err ->
            ?ERR("[~ts]更新聊天框初始化失败[bid:~w][Err:~w]", [Role#role.name, Bid, Err]),
            {false, ?T("无法创建聊天框")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% 过期处理
overdue(Role = #role{m_say = MSay = #m_say{used = BaseId, frames = Frames}}) ->
    Now = date:unixtime(),
    NewFrames = [Frame || Frame = #say_frame{expire_time = ExpireTime} <- Frames, (ExpireTime =:= 0 orelse ExpireTime > Now)],
    NewBaseId = case lists:keyfind(BaseId, #say_frame.base_id, NewFrames) of
                    false ->
                        case NewFrames of
                            [#say_frame{base_id = NextBaseId} | _] ->
                                NextBaseId;
                            _ -> 0
                        end;
                    _ -> BaseId
                end,
    NewMSay = MSay#m_say{used = NewBaseId, frames = NewFrames},
    Role#role{m_say = NewMSay}.

%% @doc 推送激活聊天框数据
push_frame(Role, Frame) ->
    role:pack_send(Role, 12703, {[Frame]}),
    ok.

%% @doc 推送设置聊天框协议
push_used_frame(Role = #role{m_say = #m_say{used = Used}}) ->
    role:pack_send(Role, 12701, {Used}),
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
same_group([Frame = #say_frame{base_id = BaseId} | Rest], Group) ->
    case say_data:get(BaseId) of
        Data = #say_frame_data{group = Group} ->
            {ok, Frame, Data};
        _ ->
            same_group(Rest, Group)
    end.

%% @doc 创建聊天框个性设置添加格式
make_say_frame_profile_add(Bid, Ext) ->
    profile:make_profile_add(?MODULE, Bid, Ext).

%% @doc 更新属性
update_attr(Role, #say_frame_data{attr = Attr}) ->
    case Attr of
        [_ | _] -> profile_attr:update(Role);
        _ -> Role
    end.
