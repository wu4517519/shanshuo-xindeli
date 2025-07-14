%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 称号
%%% @end
%%% Created : 18 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(honor).

%% API
-export([
         init/0
        ,login/1
        ,info/1
        ,use/2
        ,activate/2
        ,arena_elite_activate/3
        ,add/2
        ,add/3
        ,check/1
        ,set_timer/1
        ,set_overdue/1
        ,do_set_overdue/2
        ,del/2
        ,update/3
        ,init_frame/1
        ,make_honor/3
        ,make_honor/4
        ,apply_add/2
        ,apply_del/2
        ,get_add_exp/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("honor.hrl").
-include("profile.hrl").
-include("log.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================

-export([gm_activate/2]).

%% @doc 激活并使用称号
gm_activate(Role, #{base_id := BaseId}) ->
    case honor_data:get(BaseId) of
        Data = #honor_data{} ->
            Add = make_honor_profile_add(BaseId, #{}),
            case make_honor(Role, Add, Data) of
                {ok, NewHonor, RplHonor} ->
                    NRole = update(Role, NewHonor, RplHonor),
                    SetRole = set_timer(NRole, NewHonor),
                    NewRole = update_attr(SetRole, Data),
                    push_frame(NewRole, NewHonor),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("无法激活未知的称号")}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_honor{}.
init() -> #m_honor{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{id = RoleId, m_honor = MHonor = #m_honor{list = List}}) ->
    AList = honor_mgr:role_honors(RoleId),
    NewList = calc_dynamic_honor(List, AList, []),
    Role1 = Role#role{m_honor = MHonor#m_honor{list = NewList}},
    OverRole = overdue(Role1),
    {ok, set_timer(OverRole)}.
calc_dynamic_honor([], AList, L) ->
    L1 = [#honor{base_id = Bid} || Bid <- AList, not lists:keymember(Bid, #honor.base_id, L)],
    L1 ++ L;
calc_dynamic_honor([Honor = #honor{base_id = Bid} | T], AList, L) ->
    case honor_data:get(Bid) of 
        #honor_data{dynamic = 1} ->
            case lists:member(Bid, AList) of 
                false ->
                    calc_dynamic_honor(T, AList, L);
                _ ->
                    calc_dynamic_honor(T, AList, [Honor | L])
            end;
        _ ->
            calc_dynamic_honor(T, AList, [Honor | L])
    end.

%% @doc 获取挂机经验加成
-spec get_add_exp(#role{}) -> pos_integer().
get_add_exp(#role{m_honor = #m_honor{list = List}}) ->
    Fun = fun(#honor{base_id = BaseId}, Acc) ->
        case honor_data:get(BaseId) of
            #honor_data{add_exp = Add} ->
                Add + Acc;
            _ ->
                Acc
        end
    end,
    lists:foldl(Fun, 0, List).

%% @doc 删除称号
-spec del(#role{}, BaseId :: pos_integer()) -> {ok, #role{}}.
del(Role = #role{m_honor = MHonor = #m_honor{list = List, used = Used}}, BaseId) ->
    DelRole =
        case lists:keydelete(BaseId, #honor.base_id, List) of
            NewList = [#honor{base_id = UseBaseId} | _] ->
                NRole =
                    case Used =:= BaseId of
                        false ->
                            NewMHonor = MHonor#m_honor{list = NewList},
                            Role#role{m_honor = NewMHonor};
                        true ->
                            NewMHonor = MHonor#m_honor{list = NewList, used = UseBaseId},
                            Role#role{m_honor = NewMHonor}
                    end,
                set_timer(NRole);
            [] ->
                NewMHonor = MHonor#m_honor{list = [], used = 0},
                Role#role{m_honor = NewMHonor}
        end,
    NewRole = profile_attr:update(DelRole),
    {ok, NewRole}.

%% @doc 称号信息
-spec info(#role{}) -> {ok, HonorBid :: pos_integer(), list()}.
info(#role{m_honor = #m_honor{list = List, used = HonorBid}}) ->
    {ok, HonorBid, List}.

%% @doc 使用称号
-spec use(#role{}, BaseId :: integer()) -> {ok, #role{}} | {false, binary()}.
use(#role{m_honor = #m_honor{used = BaseId}}, BaseId) ->
    {false, ?T("当前正在使用此称号")};
use(Role = #role{m_honor = MHonor = #m_honor{list = List}}, BaseId) ->
    case lists:keyfind(BaseId, #honor.base_id, List) of
        #honor{base_id = BaseId} ->
            NewMHonor = MHonor#m_honor{used = BaseId},
            NewRole = Role#role{m_honor = NewMHonor},
            push_used_frame(NewRole),
            {ok, NewRole};
        _ ->
            {false, ?T("您还未激活此称号")}
    end.

%% @doc 激活称号
-spec activate(#role{}, map()) -> {ok, #role{}} | {false, binary()}.
activate(Role, #{base_id := BaseId}) ->
    case honor_data:get(BaseId) of
        Data = #honor_data{is_panel = ?true, loss = LossCfg = [_ | _]} ->
            Loss = format:val_to_loss(LossCfg, del_honor),
            case role_gain:do(Role, Loss) of
                {ok, LossRole} ->
                    Add = make_honor_profile_add(BaseId, #{}),
                    case make_honor(Role, Add, Data) of
                        {ok, NewHonor, RplHonor} ->
                            NRole = update(LossRole, NewHonor, RplHonor),
                            TimerRole = set_timer(NRole, NewHonor),
                            NewRole = update_attr(TimerRole, Data),
                            push_frame(NewRole, NewHonor),
                            log(NewRole, Role, NewHonor, RplHonor, #{log_title => ?T("激活"), gl => Loss}),
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]激活称号失败:~w", [Role#role.name, Err]),
                    {false, ?T("道具不足，无法激活")}
            end;
        #honor_data{} ->
            {false, ?T("活动称号，获得时自动激活")};
        _Data ->
            ?DEBUG("[~ts]无法激活未知的称号:~w", [Role#role.name, _Data]),
            {false, ?T("无法激活未知的称号")}
    end.

%% 精英赛激活称号
-spec arena_elite_activate(#role{}, pos_integer(), pos_integer()) -> #role{}.
arena_elite_activate(Role = #role{m_honor = #m_honor{list = List}}, Rank, EndTime) ->
    case arena_elite_data:get_honor_id(Rank) of
        BaseId when BaseId =/= 0 ->
            case honor_data:get(BaseId) of
                Data = #honor_data{} ->
                    case lists:keyfind(BaseId, #honor.base_id, List) of
                        #honor{expire_time = EndTime} ->  %% 该赛季已获得该奖励
                            Role;
                        _ ->
                            Date = date:seconds_to_datetime(EndTime),
                            NewData = Data#honor_data{expire_type = ?item_expire_enddate, expire_time = Date},
                            Add = make_honor_profile_add(BaseId, #{}),
                            case make_honor(Role, Add, NewData) of
                                {ok, NewHonor, RplHonor} ->
                                    NRole = update(Role, NewHonor, RplHonor),
                                    TimerRole = set_timer(NRole, NewHonor),
                                    NewRole = update_attr(TimerRole, NewData),
                                    push_frame(NewRole, NewHonor),
                                    log(NewRole, Role, NewHonor, RplHonor, #{log_title => ?T("激活"), gl => []}),
                                    NewRole;
                                {false, Msg} ->
                                    ?ERR("[~ts]激活精英赛称号失败:~w ~w ~w", [Role#role.name, Rank, BaseId, Msg]),
                                    Role
                            end
                    end;
                _ ->
                    ?ERR("[~ts]激活精英赛称号失败:~w ~w", [Role#role.name, Rank, BaseId]),
                    Role
            end;
        _ -> Role
    end.

%% 异步称号激活处理
-spec apply_add(#role{} | role_id(), Bid::non_neg_integer()) -> ok | {ok, #role{}}.
apply_add(Role = #role{}, Bid) ->
    case add(Role, Bid) of 
        {ok, NRole} ->
            {ok, NRole};
        _ -> 
            ok 
    end;
apply_add(RoleId, Bid) ->
    role_lib:cast(by_id, RoleId, {?MODULE, apply_add, [Bid]}).

%% 异步称号删除处理
-spec apply_del(#role{} | role_id(), Bid::non_neg_integer()) -> ok.
apply_del(Role = #role{}, Bid) ->
    del(Role, Bid);
apply_del(RoleId, Bid) ->
    role_lib:cast(by_id, RoleId, {?MODULE, apply_del, [Bid]}).

%% @doc 添加称号
-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer()) -> ok | {ok, #role{}} | {false, binary()}.
add(RoleOrId, Bid) ->
    add(RoleOrId, Bid, #{}).

-spec add(RoleOrId :: #role{} | tuple(), Bid :: integer(), Ext :: map()) -> ok | {ok, #role{}} | {false, binary()}.
add(Role = #role{}, Bid, Ext) ->
    case honor_data:get(Bid) of
        Data = #honor_data{} ->
            ProfileAdd = make_honor_profile_add(Bid, Ext),
            case make_honor(Role, ProfileAdd, Data) of
                {ok, NewHonor, RplHonor} ->
                    NRole = update(Role, NewHonor, RplHonor),
                    NewRole = update_attr(NRole, Data),
                    log(NewRole, Role, NewHonor, RplHonor),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的称号Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的称号")}
    end;
add(RoleId = {_Rid, _SrvId}, Bid, Ext) ->
    profile_mgr:async_add(RoleId, honor, Bid, Ext).

%% @doc 更新称号
-spec update(#role{}, NHonor :: #honor{}, RplHonor :: #honor{} | undefined) -> #role{}.
update(Role = #role{m_honor = MHonor = #m_honor{list = List, used = UseBaseId}}, NewHonor = #honor{base_id = BaseId}, RplHonor) ->
    {NewList, RplBaseId} = case RplHonor of
                            #honor{base_id = RplBid} ->
                                DelList = lists:keydelete(RplBid, #honor.base_id, List),
                                {lists:keystore(BaseId, #honor.base_id, DelList, NewHonor), RplBid};
                            _ ->
                                {lists:keystore(BaseId, #honor.base_id, List, NewHonor), 0}
                        end,
    NewMHonor = case UseBaseId =:= 0 orelse UseBaseId =:= RplBaseId of
                    true -> MHonor#m_honor{list = NewList, used = BaseId};
                    _ -> MHonor#m_honor{list = NewList}
                end,
    Role#role{m_honor = NewMHonor}.

%% @doc 过期检查
-spec check(#role{}) -> {ok, #role{}}.
check(Role) ->
    NRole = overdue(Role),
    NewRole = profile_attr:update(NRole),
    {ok, set_timer(NewRole)}.

%% @doc 初始化称号数据
-spec init_frame(Data :: #honor{} | pos_integer()) -> {ok, #honor{}} | {false, binary()}.
init_frame(#honor_data{base_id = BaseId, expire_type = ExpireType, expire_time = ExpireTime}) ->
    {_NewExpireType, NewExpireTime} = item:make_expire(BaseId, ExpireType, ExpireTime),
    {ok, #honor{base_id = BaseId, expire_time = NewExpireTime}};
init_frame(BaseId) ->
    case honor_data:get(BaseId) of
        Data = #honor_data{} ->
            init_frame(Data);
        _ ->
            {false, ?T("无法初始化未知的称号")}
    end.

%% @doc 称号日志
-spec log(NRole :: #role{}, Role :: #role{}, Honor :: #honor{}, RplHonor :: #honor{}) -> ok.
log(NRole, Role, Honor, RplHonor) ->
    log(NRole, Role, Honor, RplHonor, #{}).
log(NRole, Role, #honor{base_id = BaseId, expire_time = ExpireTime}, RplHonor, LogData) ->
    LogTitle = maps:get(log_title, LogData, ?T("获得")),
    GL = maps:get(gl, LogData, []),
    LogMsg = case RplHonor of
                 #honor{base_id = RplBaseId, expire_time = RplExpireTime} ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w,RplBid:~w,RplExpire:~w"), [LogTitle, BaseId, ExpireTime, RplBaseId, RplExpireTime]);
                 _ ->
                     util:fbin(?LS("~ts:Bid:~w,Expire:~w"), [LogTitle, BaseId, ExpireTime])
             end,
    log:save(log_profile, {GL, Role, NRole, ?log_honor, LogMsg}),
    ok.

%% @doc 构建称号
-spec make_honor(#role{}, Add :: #profile_add{}, Data :: #honor_data{}) -> {ok, #honor{}, #honor{} | undefined} | {false, Msg :: binary()}.
make_honor(Role, ProfileAdd, AddData) ->
    make_honor(Role, ProfileAdd, AddData, #{}).

-spec make_honor(#role{}, Add :: #profile_add{}, Data :: #honor_data{}, Opt :: map()) -> {ok, #honor{}, #honor{} | undefined} | {false, Msg :: binary()}.
make_honor(Role = #role{m_honor = #m_honor{list = Frames}}, ProfileAdd, AddData = #honor_data{group = Group}, Opt) ->
    case same_group(Frames, Group) of
        {ok, _RplHonor, #honor_data{expire_type = ?item_expire_null}} ->
            {false, ?T("已激活该永久性的称号，无需再次激活")};
        {ok, RplHonor, _Data} ->
            make_honor(Role, ProfileAdd, AddData, RplHonor, Opt);
        false ->
            make_honor(Role, ProfileAdd, AddData, undefined, Opt)
    end.
make_honor(Role, Add, AddData = #honor_data{base_id = Bid, overlap = Overlap, expire_type = AddExpireType}, RplHonor, _Opt) ->
    case init_frame(AddData) of
        {ok, AddHonor = #honor{expire_time = ExpireTime}} ->
            case AddExpireType =:= ?item_expire_null of
                false ->                        % 根据时效类型，处理过期时间
                    case {Overlap, RplHonor} of
                        {?profile_overlap_acc, #honor{expire_time = OldExpireTime}} -> % 累加
                            NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                            {ok, AddHonor#honor{expire_time = NewTime}, RplHonor};
                        {?profile_overlap_cover, #honor{expire_time = OldExpireTime}} -> % 覆盖
                            case ExpireTime > OldExpireTime of
                                true ->
                                    NewTime = calc_expire_time(Overlap, OldExpireTime, ExpireTime, Add),
                                    {ok, AddHonor#honor{expire_time = NewTime}, RplHonor};
                                false ->
                                    {false, ?T("当前称号时间更长，无需再次激活")}
                            end;
                        {_, undefined} ->       % 没有同组称号，新增称号
                            Now = date:unixtime(),
                            ElapseTime = elapse_time(Add, Now),
                            NewTime = ExpireTime - ElapseTime,
                            case NewTime > Now of
                                true ->
                                    {ok, AddHonor#honor{expire_time = NewTime}, RplHonor};
                                false ->
                                    ?INFO("[~ts]称号已过期Bid:~w, ExTime:~w, Now:~w", [Role#role.name, Bid, ExpireTime, Now]),
                                    {false, ?T("称号已过期")}
                            end;
                        {_, #honor{base_id = Bid}} ->
                            {false, ?T("无法替换相同的称号")};
                        Unknow ->
                            ?ERR("[~ts]更新称号失败[bid:~w][Err:~w]", [Role#role.name, Bid, Unknow]),
                            {false, ?T("未处理的称号时效")}
                    end;
                true ->                         % 永久类型，直接替换/新增
                    {ok, AddHonor, RplHonor}
            end;
        Err ->
            ?ERR("[~ts]更新称号初始化失败[bid:~w][Err:~w]", [Role#role.name, Bid, Err]),
            {false, ?T("无法创建称号")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 设置过期检查
set_timer(Role = #role{m_honor = #m_honor{list = L}}) ->
    Now = date:unixtime(),
    case [ExpireTime - Now || #honor{expire_time = ExpireTime} <- L, ExpireTime > 0] of
        [] -> Role;
        TL ->
            T = max(1, lists:min(TL)),
            role_timer:set(#timer{id = honor_check_timer, timeout = T * 1000, m = ?MODULE, f = check, a = []}, Role)
    end.
set_timer(Role, #honor{base_id = BaseId}) ->
    case honor_data:get(BaseId) of
        #honor_data{expire_type = ?item_expire_null} -> Role;
        _ -> set_timer(Role)
    end;
set_timer(Role, _Honor) ->
    set_timer(Role).

%% @doc 设置称号过期（GM用）
set_overdue(Role = #role{m_honor = MHonor = #m_honor{list = List}}) ->
    NewList = do_set_overdue(List, []),
    NewMHonor = MHonor#m_honor{list = NewList},
    Role#role{m_honor = NewMHonor}.

do_set_overdue([], NList) ->
    NList;
do_set_overdue([Honor = #honor{} | T], NList) ->
    Now = date:unixtime(),
    NewExpireTime = Now - 60,
    NewHonor = Honor#honor{expire_time = NewExpireTime},
    do_set_overdue(T, [NewHonor | NList]).

%% 过期处理
overdue(Role = #role{id = RoleId, m_honor = MHonor = #m_honor{used = BaseId, list = List}}) ->
    {NewList, OldList} = do_overdue(List, [], []),
    NewBaseId = case lists:keyfind(BaseId, #honor.base_id, NewList) of
                    false ->
                        case NewList of
                            [#honor{base_id = NextBaseId} | _] ->
                                NextBaseId;
                            _ -> 0
                        end;
                    _ -> BaseId
                end,
    NewMHonor = MHonor#m_honor{used = NewBaseId, list = NewList},
    Role2 = Role#role{m_honor = NewMHonor},
    case length(OldList) > 0 of
        true ->
            Str = get_overdue(OldList, <<>>),
%%            mail:send(RoleId, {?T("称号已过期"), color:msg(?T("尊敬的冒险者大人，您的称号~ts已过期，所附加的属性加成随之消失！"), [{green, Str}]), [], [], ?T("称号已过期"), ?day_s + date:unixtime()});
            {ok, RoleT} = mail:add(Role2, {?T("称号已过期"), color:msg(?T("尊敬的冒险者大人，您的称号~ts已过期，所附加的属性加成随之消失！"), [{green, Str}]), [], [], ?T("称号已过期"), ?day_s + date:unixtime()}),
            RoleT;
        _ ->
            Role2
    end.

get_overdue([], Str) ->
    Str;
get_overdue([#honor{base_id = Bid} | T], Str) ->
    case honor_data:get(Bid) of
        #honor_data{name = Name} ->
            NStr = case Str of
                       <<>> -> <<"“"/utf8, Name/binary, "”"/utf8>>;
                       _ -> <<Str/binary, ",“"/utf8, Name/binary, "”"/utf8>>
                   end,
            get_overdue(T, NStr);
        _ ->
            get_overdue(T, Str)
    end.

do_overdue([], NewList, OldList) ->
    {NewList, OldList};
do_overdue([Honor = #honor{expire_time = ExpireTime} | T], NewList, OldList) ->
    Now = date:unixtime(),
    case (ExpireTime =:= 0 orelse ExpireTime > Now) of
        true ->
            do_overdue(T, [Honor | NewList], OldList);
        _ ->
            do_overdue(T, NewList, [Honor | OldList])
    end.

%% @doc 推送激活称号数据
push_frame(Role, Frame) ->
    role:pack_send(Role, 23303, {[Frame]}),
    ok.

%% @doc 推送设置称号协议
push_used_frame(Role = #role{m_honor = #m_honor{used = Used}}) ->
    role:pack_send(Role, 23301, {Used}),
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
same_group([Honor = #honor{base_id = BaseId} | Rest], Group) ->
    case honor_data:get(BaseId) of
        Data = #honor_data{group = Group} ->
            {ok, Honor, Data};
        _ ->
            same_group(Rest, Group)
    end.

%% @doc 创建称号个性设置添加格式
make_honor_profile_add(Bid, Ext) ->
    profile:make_profile_add(?MODULE, Bid, Ext).

%% @doc 更新属性
update_attr(Role, #honor_data{attr = Attr}) ->
    case Attr of
        [_ | _] -> profile_attr:update(Role);
        _ -> Role
    end.
