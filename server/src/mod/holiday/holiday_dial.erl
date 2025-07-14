%%----------------------------------------------------
%% 轮盘抽奖
%%
%% @author yanziqiao<741287960@qq.com>
%%----------------------------------------------------
-module(holiday_dial).
-behaviour(gen_server).
-export([
    init/0,
    login/1,
    push_dial_info/1,
    do_dial/3,
    push_ref_dial_info/2,
    ref/2,
    get_award/3,
    zero_flush/1,
    do_add_log/3
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("dial.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").
-include("holiday.hrl").
-include("activity.hrl").
-include("trigger.hrl").
-include("vip.hrl").

%% 初始化
init() ->
    #m_dial{}.

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{m_dial = MDial = #m_dial{info = List}}) ->
    AllList = lists:usort(dial_data:list()),
    NList = ref_data(Role, AllList, List, []),
    Role#role{m_dial = MDial#m_dial{info = NList}};
login(Role) ->
    AllList = lists:usort(dial_data:list()),
    NList = ref_data(Role, AllList, [], []),
    Role#role{m_dial = #m_dial{info = NList, reset_time = date:unixtime()}}.

ref_data(_Role, [], _List, L) -> L;
ref_data(Role, [Type|Other], List, L) ->
    case lists:keyfind(Type, #dial_info.type, List) of
        Data = #dial_info{} ->
            NewDialInfo = ref_lucky(Data),
            ref_data(Role, Other, List, [NewDialInfo|L]);
        _ ->
            RandList = do_ref(Role, Type),
            LimitCount = do_add_limit_count(Type, RandList, []),
            ref_data(Role, Other, List, [#dial_info{type = Type, rand_lists = RandList, item_limit_count = LimitCount}|L])
    end.

% 处理抽中后M次必不出数据
do_add_limit_count(Type, RandIds, List) ->
    NApearList = [{RandId, Count+1} || {RandId, Count}<- List],
    do_add_limit_count2(Type, RandIds, NApearList).
do_add_limit_count2(_Type, [], ApearList) -> ApearList;
do_add_limit_count2(Type, [{_Num, RandId, _LimitNum} | RandIds], ApearList) ->
    case dial_data:get_item_must_no_count({Type, RandId}) of
        T when T > 0 ->
            do_add_limit_count2(Type, RandIds, lists:keystore(RandId, 1, ApearList, {RandId, 0}));
        _ ->
            do_add_limit_count2(Type, RandIds, ApearList)
    end;
do_add_limit_count2(Type, [RandId | RandIds], ApearList) ->
    case dial_data:get_item_must_no_count({Type, RandId}) of
        T when T > 0 ->
            do_add_limit_count2(Type, RandIds, lists:keystore(RandId, 1, ApearList, {RandId, 0}));
        _ ->
            do_add_limit_count2(Type, RandIds, ApearList)
    end.

%% 刷新转盘道具
do_ref(#role{lev = Lev, m_dial = #m_dial{info = Info}}, Type) ->
    Num = get_type_num(Type),
    ItemLimitCount = case lists:keyfind(Type, #dial_info.type, Info) of
        #dial_info{item_limit_count = ItemLimitCountT} ->
            ItemLimitCountT;
        _ -> []
    end,
    do_ref(ItemLimitCount, Num, Lev, Type, []).
do_ref(_ItemLimitCount, Num, _Lev, _Type, L) when Num =< 0 -> L;
do_ref(ItemLimitCount, Num, Lev, Type, L) ->
    RandList = dial_data:get_rand_list({Type, Num}),

    Fun = fun({Id, MinLev, MaxLev, Pro, LimitNum}, Acc) ->
        case Lev >= MinLev andalso Lev < MaxLev of
            true ->
                NoMustCount = list_util:keyfind(Id, ItemLimitCount, 9999),
                MustNoMustCount = dial_data:get_item_must_no_count({Type, Id}),
                case NoMustCount >= MustNoMustCount of
                    true ->
                        [{Id, Pro, LimitNum}|Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    RandList1 = lists:foldl(Fun, [], RandList),
%%    RandList1 = [{Id, Pro, LimitNum}||{Id, MinLev, MaxLev, Pro, LimitNum}<- RandList, Lev >= MinLev andalso Lev < MaxLev],

    {Id, _Pro, LimitNum} = util:rand_list(RandList1, 2),
    do_ref(ItemLimitCount, Num - 1, Lev, Type, [{Num, Id, LimitNum} | L]).

%%do_ref2(_Type, _Lev, List, []) -> List;
%%do_ref2(Type, Lev, List, [Pos | AwardPosList]) ->
%%    case lists:keyfind(Pos, 1, List) of
%%        {OldPos, OldId, OldLimitNum} when OldLimitNum < 99 ->
%%            do_ref2(Type, Lev, lists:keystore(Pos, 1, List, {OldPos, OldId, OldLimitNum}), AwardPosList);
%%        _ ->
%%            RandList = dial_data:get_rand_list({Type, Pos}),
%%            RandList1 = [{Id, Pro, LimitNum}||{Id, MinLev, MaxLev, Pro, LimitNum}<- RandList, Lev >= MinLev andalso Lev < MaxLev],
%%            {Id, _Pro, LimitNum} = util:rand_list(RandList1, 2),
%%            do_ref2(Type, Lev, lists:keystore(Pos, 1, List, {Pos, Id, LimitNum}), AwardPosList)
%%    end.

% 获取转盘数量
get_type_num(?dial_type_1) -> dial_data:get_const(num_1);
get_type_num(_) -> dial_data:get_const(num_2).

%% @doc 0点更新 清除每天抽奖变量
zero_flush(Role = #role{m_dial = MDial = #m_dial{info = List}}) ->
    Fun = fun(Data = #dial_info{type = Type, item_limit_count = OldList}, Acc) ->
        RandList = do_ref(Role, Type),
        LimitCount = do_add_limit_count(Type, RandList, OldList),
        [Data#dial_info{rand_lists = RandList, item_limit_count = LimitCount} | Acc]
          end,
    NewList = lists:foldl(Fun, [], List),
    NewMDial = MDial#m_dial{info = NewList},
    NewRole = Role#role{m_dial = NewMDial},
    push_dial_info(NewRole),
    {ok, NewRole}.


%% @doc 抽奖全部数据
-spec push_dial_info(#role{}) -> ok | {ok, #role{}}.
push_dial_info(#role{m_dial = #m_dial{info = List}}) ->
    PushList = [{Data#dial_info{rand_lists = [{Pos, Id, util:if_true(LimitNum =< 0, ?true, ?false)}||{Pos, Id, LimitNum} <- L]}, get_log(Type)} || Data = #dial_info{type = Type, rand_lists = L} <- List],
    sys_conn:pack_send(16637, {PushList}),
    ok.

%% @doc 推送抽奖单个类型数据变化
-spec push_ref_dial_info(#role{}, pos_integer()) -> ok | {ok, #role{}}.
push_ref_dial_info(#role{m_dial = #m_dial{info = List}}, Type) ->
    case lists:keyfind(Type, #dial_info.type, List) of
        false -> ok;
        Info = #dial_info{rand_lists = RandLists} ->
            sys_conn:pack_send(16639, {Info#dial_info{rand_lists = [{Pos, Id, util:if_true(LimitNum =< 0, ?true, ?false)}||{Pos, Id, LimitNum} <- RandLists]}})
    end,
    ok.

%% @doc 探宝刷新
-spec ref(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
ref(Role = #role{m_dial = MDial = #m_dial{info = List}}, Type) ->
    Now = date:unixtime(),
    case lists:keyfind(Type, #dial_info.type, List) of
        Data = #dial_info{end_time = EndTime, item_limit_count = OldList} when Now >= EndTime ->
            NewEndTime = Now + dial_data:get_const(free_time),
            RandList = do_ref(Role, Type),
            LimitCount = do_add_limit_count(Type, RandList, OldList),
            NewList = lists:keyreplace(Type, #dial_info.type, List, Data#dial_info{item_limit_count = LimitCount, type = Type, end_time = NewEndTime, rand_lists = RandList}),
            {ok, Role#role{m_dial = MDial#m_dial{info = NewList}}};
        Data = #dial_info{item_limit_count = OldList}->
            Expend = dial_data:get_const(refreash),
            Loss = format:val_to_loss(Expend, dial_ref),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?log_dial_ref, util:fbin(?T("探宝刷新:~w"), [Type])),
                    RandList = do_ref(NRole, Type),
                    LimitCount = do_add_limit_count(Type, RandList, OldList),
                    NewList = lists:keyreplace(Type, #dial_info.type, List, Data#dial_info{item_limit_count = LimitCount, type = Type, rand_lists = RandList}),
                    {ok, NRole#role{m_dial = MDial#m_dial{info = NewList}}};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("数据错误")}
    end.

%% @doc 领取幸运值奖励
-spec get_award(#role{}, pos_integer(), pos_integer()) -> ok | {ok, #role{}}.
get_award(Role, Type, Id) ->
    case check_can_get_award(Role, Type, Id) of
        {ok, DialInfo = #dial_info{lucky = Lucky}, Award} ->
            Gain = format:val_to_gain(Award, dial_get_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, Role2} ->
                    log:log_gain(Gain, Role, Role2, ?log_dial_award, util:fbin(?T("幸运值奖励领取:~w ~w ~w"), [Type, Id, Lucky])),
                    NewDialInfo = ref_lucky(DialInfo, Id),
                    NewRole = set_dial(Role2, NewDialInfo),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} -> {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
ref_lucky(DialInfo= #dial_info{type = Type, lucky = Lucky, lucky_award = L}) ->
    AllAward = dial_data:get_lucky_list(Type),
    case [IdT || IdT <- AllAward, lists:member(IdT, L) == false] of
        [] ->
            DelLucky = dial_data:get_del_lucky({Type, lists:max(AllAward)}),
            DialInfo#dial_info{lucky = max(Lucky - DelLucky, 0), lucky_award = []};
        _ ->
            DialInfo#dial_info{lucky_award = L}
    end.
ref_lucky(DialInfo= #dial_info{type = Type, lucky = Lucky, lucky_award = L}, Id) ->
    AllAward = dial_data:get_lucky_list(Type),
    case [IdT || IdT <- AllAward, lists:member(IdT, [Id|L]) == false] of
        [] ->
            DelLucky = dial_data:get_del_lucky({Type, lists:max(AllAward)}),
            DialInfo#dial_info{lucky = max(Lucky - DelLucky, 0), lucky_award = []};
        _ ->
            DialInfo#dial_info{lucky_award = [Id|L]}
    end.

check_can_get_award(#role{m_dial = #m_dial{info = List}}, Type, Id) ->
    case lists:keyfind(Type, #dial_info.type, List) of
        Info = #dial_info{lucky_award = L, lucky = Lucky} ->
            case lists:member(Id, L) of
                true -> {false, ?T("奖励已领取")};
                _ ->
                    case dial_data:get_lucky_award(Type) of
                        L2 when is_list(L2) ->
                            case lists:keyfind(Id, 2, L2) of
                                {_, _, LimitLucky, Award} when Lucky >= LimitLucky ->
                                    {ok, Info, Award};
                                _ ->
                                    {false, ?T("没有该奖励数据")}
                            end;
                        _ ->
                            {false, ?T("找不到该奖励")}
                    end
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 请求抽奖
do_dial(Role, Type, Type2) ->
    case check_open(Role, Type, Type2) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Count = dial_data:get_count({Type, Type2}),
            ExpendItem = dial_data:get_expend_item({Type, Type2}),
            Loss = format:val_to_loss(ExpendItem, dial),
            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, Role1, _} ->
                    do_dial(Role1, Count, Loss, Type, Type2);
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.

check_open(Role, Type, Type2) ->
    Limits = dial_data:get_limit_open({Type, Type2}),
    do_check(Limits, Role).
do_check([{lev, LimitLev}|_], #role{lev = Lev}) when LimitLev>Lev -> {false, util:fbin(?T("~w级开启"), [LimitLev])};
do_check([{lev, _}|Other], Role) -> do_check(Other, Role);
do_check([{vip_lev, LimitLev}|_], #role{m_vip = #m_vip{lev = Lev}}) when LimitLev>Lev -> {false, util:fbin(?T("VIP~w方可开启此功能"), [LimitLev])};
do_check(_, _Role) -> true.

get_dial(#role{m_dial = #m_dial{info = L}}, Type) ->
    case lists:keyfind(Type, #dial_info.type, L) of
        Data = #dial_info{} -> Data;
        _ -> #dial_info{type = Type}
    end.
set_dial(Role = #role{m_dial = MDial = #m_dial{info = L}}, NewDialInfo = #dial_info{type = Type}) ->
    Role#role{m_dial = MDial#m_dial{info = lists:keystore(Type, #dial_info.type, L, NewDialInfo)}}.

%% 转盘处理
do_dial(Role = #role{name = Name}, Count, Loss, Type, Type2) ->
    DialInfo = #dial_info{count = TotulCount, lucky = Lucky, rand_lists = Items, pos_limit_count = PosLimitCount} = get_dial(Role, Type),
    RandList = dial_data:get_rand_pos(Type),
    {AwardList, NewTotulCount, NewItems, AwardPosList, NewPosLimitCount} = do_dial2(Type, Count, RandList, [], TotulCount, Items, [], PosLimitCount),
    AddLucky = dial_data:get_add_lucky({Type, Type2}),

%%    NewItems2 = do_ref2(Type, Lev, NewItems, AwardPosList),

    NewDialInfo = DialInfo#dial_info{count = NewTotulCount, lucky = Lucky + AddLucky, rand_lists = NewItems, pos_limit_count = NewPosLimitCount},
    NewRoleT = set_dial(Role, NewDialInfo),
    {NewRole, AwardList2, NoticeList} = get_award_list(NewRoleT, AwardList),
    do_notice(NewRole#role.id, Name, NoticeList),
    AddLogs = [{Name, Bid, Num} || {Bid, Num} <- NoticeList],
    case AddLogs of
        [_|_] ->
            erlang:send_after(5000, self(), {apply_async, {?MODULE, do_add_log, [Type, AddLogs]}});
%%            info({add_log, Type, AddLogs});
        _ ->
            ok
    end,

    OtherAward = dial_data:get_add_item({Type, Type2}),
    GL = format:val_to_gain(AwardList2 ++ OtherAward, make_dial),
    case role_gain:do(NewRole, GL) of
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, NewRole2} ->
            log:log_gain(GL ++ Loss, Role, NewRole2, get_ls(Type, Type2), util:fbin("类型:~w,~w 起始第~w次转盘  总共~w次, 奖励:~w ", [Type, Type2, TotulCount, (NewTotulCount-TotulCount), AwardList2])),
            case Count of
                10 ->
                    log:save(join, {NewRole, ?LS("功能玩法"), get_ls(Type, Type2)});
                _ ->
                    log:save(join, {NewRole, ?LS("功能玩法"), get_ls(Type, Type2)})
            end,
            FireRole = case Type =:= 1 of
                           true ->
                               {ok, FireRole1} = holiday_lucky_dog_lib:fire(NewRole2, evt_dial, Count),
                               FireRole1;
                           _ ->
                               NewRole2
                       end,
            NewRole3 = role_trigger:fire(#evt_dial{count = Count}, FireRole),
            rank_listener:handle(treasure, NewRole3, 1),
            {ok, NewRole3, [], OtherAward, AwardList2, AwardPosList}
    end.

do_add_log(_Role, Type, AddLogs) ->
    info({add_log, Type, AddLogs}),
    ok.

get_ls(1, 1) -> <<"幸运探宝单抽"/utf8>>;
get_ls(1, 2) -> <<"幸运探宝十五连抽"/utf8>>;
get_ls(2, 1) -> <<"高级探宝红钻单抽"/utf8>>;
get_ls(2, 2) -> <<"高级探宝十连抽"/utf8>>.

get_limit_count(Pos, Items) ->
    case lists:keyfind(Pos, 1, Items) of
        {_, _, LimitCount} when LimitCount > 0 ->
            LimitCount;
        _ ->
            0
    end.
get_award_id(Pos, Items) ->
    case lists:keyfind(Pos, 1, Items) of
        {_, RandId, _} ->
            RandId;
        _ ->
            0
    end.

%% 转盘计算
do_dial2(_Type, 0, _RandList, L, TotulCount, Items, L2, PosLimitCount) ->
    {L, TotulCount, Items, L2, PosLimitCount};
do_dial2(Type, Count, RandList, L, TotulCount, Items, L2, PosLimitCount) ->
    %% 按概率抽取物品
    Fun = fun({Pos, Pro}, Acc) ->
        case get_limit_count(Pos, Items) > 0 of
            true ->
                MustNoCount = dial_data:get_pos_must_no_count({Type, Pos}),
                DoCount = list_util:keyfind(Pos, PosLimitCount, 999),
                case DoCount >= MustNoCount of
                    true ->
                        [{Pos, Pro} | Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    RandList2 = lists:foldl(Fun, [], RandList),
%%    RandList2 = [{Pos, Pro}||{Pos, Pro}<- RandList, get_limit_count(Pos, Items) > 0],
    {RandPos, _} = util:rand_list(RandList2, 2),



    LimitNum = get_limit_count(RandPos, Items),
    Id = get_award_id(RandPos, Items),
    {AwardId, AwardNum, IsNotice} = dial_data:get_award_by_id(Id),
    NewItems = lists:keystore(RandPos, 1, Items, {RandPos, Id, LimitNum - 1}),

    NLimitCount = [{RandId, Count+1} || {RandId, Count}<- PosLimitCount],
    NewPosLimitCount = lists:keystore(RandPos, 1, NLimitCount, {RandPos, 0}),

    do_dial2(Type, Count-1, RandList, [{AwardId, AwardNum, IsNotice}|L], TotulCount+1, NewItems, [RandPos | L2], NewPosLimitCount).

%% 计算奖励列表与传闻列表
get_award_list(Role, AwardList) ->
    get_award_list(Role, AwardList, [], []).
get_award_list(Role, [], L, L2) ->
    {Role, L, L2};
get_award_list(Role, [{ItemId, ItemNum, Notice}|AwardList], L, L2) ->
    {NewRole, NewL} = gift:get_show_items(Role, ItemId, ItemNum),
    NewL2 = case Notice == 0 of
                true ->
                    L2;
                _ -> [{ItemId, ItemNum}|L2]
            end,
    get_award_list(NewRole, AwardList, NewL ++ L, NewL2).

%% 传闻处理
do_notice(_Rid, _Name, []) ->
    skip;
do_notice(RoleId = {Rid, SrvId}, Name, [{ItemId, ItemNum}| Rest] ) ->
    Msg = util:format_ex(?T("天降福运, 恭喜~s在幸运探宝活动中获得了~s！"), [color:format({name, {Rid, SrvId}, Name}), color:format({item, {ItemId, ItemNum}})]),
    notice:broadcast(rumor, Msg),
    do_notice(RoleId, Name, Rest).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    dets:open_file(dial_log, [{file, "./dets/dial_log.dets"}, {keypos, 1}]),
    ets:new(dial_log, [set,named_table, public, {keypos, 1}]),
    dets:to_ets(dial_log, dial_log),
    ets:delete(dial_log, all),
    dets:delete(dial_log, all),
    State = #state{},
    activity_global:set_and_push(?activity_dial, ?activity_status_start, []),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({add_log, Key, AddLogs}, State) ->
    Logs = get_log(Key),
    NewLogs = lists:sublist(AddLogs ++ Logs, ?dial_max_log),
    ets:insert(dial_log, {Key, NewLogs}),
    role_group:pack_send(world, 16641, {Key, NewLogs}),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:insert(dial_log, ets:tab2list(dial_log)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 获取日志信息
-spec get_log(any()) -> list().
get_log(Key) ->
    case ets:lookup(dial_log, Key) of
        [{Key, Logs}] -> Logs;
        _ -> []
    end.
