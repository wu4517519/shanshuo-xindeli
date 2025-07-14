%%----------------------------------------------------
% 活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_lib).
-export([
    get_tbid/1
    ,get_holiday_type/1
    ,list_type_holiday/1
    ,list_type_holiday/2
    ,get_holiday/1
    ,get_holiday_list/1
    ,get_holiday_list/2
    ,get_open_holiday/2
    ,get_open_holiday/1
    ,get_open_holiday_list/1
    ,is_open/1
    ,get_holiday_value/2
    ,set_holiday_value/3
    ,get_tv_val/2
    ,get_tv_val/3
    ,set_tv_val/4
    ,get_total_id_by_bid/1
    ,is_open_list/2
    ,get_mod/1
    ,qry/2
    ,push_holiday_one/2
    ,push_can_get_rewrd/1
    ,to_client_item/1
    ,to_client_item/2
    ,get_end_time/1
    ,get_tv_timeout/1
    ,reset_tv_timeout/2
    ,get_tv_camp_id/1
    ,check_cond/2
    ,get_holiday_data/1
    ,to_expire_data/1
    ,get_expire_holiday/1
    ,get_main_ico/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("var.hrl").
-include("role_misc.hrl").
-include("condition.hrl").

%% @doc 获取类型基本ID
-spec get_tbid(integer()) -> integer().
get_tbid(Bid) when Bid > 9990000 -> Bid - 9990000;
get_tbid(Bid) when Bid > 990000 -> Bid - 990000;
get_tbid(Bid) when Bid > 90000 -> Bid - 90000;
get_tbid(Bid) -> Bid.

%% @doc 获取活动类型(运营、开服、都是9开头)
-spec get_holiday_type(pos_integer()) -> 0..3.
get_holiday_type(Bid) when Bid > 9990000 -> ?holiday_type_mergesrv;
get_holiday_type(Bid) when Bid > 990000 -> ?holiday_type_role;
get_holiday_type(Bid) when Bid > 90000 -> ?holiday_type_opensrv;
get_holiday_type(Bid) when Bid > 1000 -> ?holiday_type_normal;
get_holiday_type(_Bid) -> ?holiday_type_normal.

%% @doc 获取指定类型所有子活动（精彩活动包含：开服、运营、个人活动）
-spec list_type_holiday(Type::all|0..3) -> list().
list_type_holiday(all) ->
    list_type_holiday(?holiday_type_role) ++ ets:tab2list(?ets_holiday);
list_type_holiday(?holiday_type_role) ->
    [(holiday_role_data:get(CampId))#holiday{start_time = StartTime, end_time = EndTime, tbid = get_tbid(Bid)}
     || {Bid, #{start_time := StartTime, end_time := EndTime, camp_id := CampId}} <- maps:to_list(get(?holiday_role_son_cache))];
list_type_holiday(?holiday_type_wonderful) ->
    list_type_holiday(?holiday_type_role) ++ list_type_holiday(?holiday_type_opensrv);
list_type_holiday(Type) ->
    do_list_type_holiday(Type).
list_type_holiday(Role, Type) ->
    L = list_type_holiday(Type),
    [H || H <- L, check_cond(Role, H) =:= true].

do_list_type_holiday(Type) ->
    HolidayList = ets:tab2list(?ets_holiday),
    F = fun(XHoliday = #holiday{bid = XBid}, XSum) ->
        case holiday_lib:get_holiday_type(XBid) of
            Type -> [XHoliday | XSum];
            _ -> XSum
        end
    end,
    lists:foldr(F, [], HolidayList).

%% @doc 推送可领取奖励
-spec push_can_get_rewrd(#role{}) -> ok.
push_can_get_rewrd(Role) ->
    role:redirect(Role#role.pid, 16602, {}),
    ok.

%% 推送某一个节日活动
push_holiday_one(#role{pid = Pid}, Bid) when is_pid(Pid) ->
    role:redirect(Pid, 16603, {Bid}),
    ok.

%% @doc 根据ID获取规则处理模块
-spec get_mod(pos_integer()) -> atom().
get_mod(1021) -> holiday_accumulate;      %% 新版积天豪礼
get_mod(Bid) when Bid >= 1000 andalso Bid =< 1999 -> holiday_rule_charge;      %% 充值
get_mod(Bid) when Bid >= 2000 andalso Bid =< 2999 -> holiday_rule_spend;        %% 消费
get_mod(3001) -> holiday_rule_boss;        %% 功能 活动BOSS 
get_mod(Bid) when Bid >= 3000 andalso Bid =< 3999 -> holiday_rule_func;        %% 功能
get_mod(Bid) when Bid >= 4000 andalso Bid =< 4999 -> holiday_rule_online;    %% 在线类
get_mod(Bid) when Bid >= 5000 andalso Bid =< 5999 -> holiday_rule_interest;    %% 趣味
get_mod(Bid) when Bid >= 6000 andalso Bid =< 6999 -> holiday_rule_other;    %% 其它类
get_mod(Bid) when Bid >= 7000 andalso Bid =< 7999 -> holiday_rule_rank;    %% 排行榜类
get_mod(Bid) when Bid >= 8000 andalso Bid =< 8999 -> holiday_rule_desc;    %% 描述展示类
get_mod(Bid) when Bid >= 90000 -> get_mod(get_tbid(Bid));
get_mod(_) -> undefined.

%% @doc 查询 % {RemainSec, MyAim, L, IntArgList};
-spec qry(pos_integer(), #role{}) -> tuple().
qry(Bid, Role) ->
    case get_mod(Bid) of
        undefined -> {0, 0, 0, [], [], [], <<>>, []};
        Mod ->
            case get_holiday(Bid) of
                Holiday = #holiday{cli_type = CliType} ->
                    case check_cond(Role, Holiday) of
                        false -> {CliType, 0, 0, [], [], [], <<>>, []};
                        true ->
                            case lists:member(Bid, ?id_list_filter_gain) of
                                false ->
                                    do_qry(Holiday, Mod, Role);
                                _ ->
                                    case holiday_rule:is_gain_reward(Role, Holiday) of
                                        true when Bid == ?hd_1046_rmb_charge_skin_special orelse Bid == ?hd_91046_rmb_charge_skin_special orelse Bid == ?hd_991046_rmb_charge_skin_special ->
                                            {CliType, 0, 1, [], [], [], <<>>, []};
                                        true -> {CliType, 0, 0, [], [], [], <<>>, []};
                                        false ->
                                            do_qry(Holiday, Mod, Role)
                                    end
                            end
                    end;
                _ -> 
                    {0, 0, 0, [], [], [], <<>>, []}
            end
    end.

do_qry(Holiday = #holiday{cli_type = CliType}, Mod, Role) ->
    case Mod:qry(Holiday, Role) of
        {RemainSec, MyAim, [], ItemEff, IntArgList, CliReward, RankList} ->
            AimList = [{0, <<>>, 0, [], []}],
            {CliType, RemainSec, MyAim, AimList, ItemEff, IntArgList, CliReward, RankList};
        {RemainSec, MyAim, AimList, ItemEff, IntArgList, CliReward, RankList} ->
            {CliType, RemainSec, MyAim, AimList, ItemEff, IntArgList, CliReward, RankList};
        {error, _Reason} -> 
            {CliType, 0, 0, [], [], [], <<>>, []}
    end.

%% @doc 获取指定基础ID活动列表
get_holiday_list([]) -> [];
get_holiday_list(Bids) ->
    get_holiday_list(Bids, []).
get_holiday_list([], Acc) -> Acc;
get_holiday_list([Bid | Rest], Acc) ->
    NewAcc = case get_holiday(Bid) of
                 Holiday = #holiday{} ->
                     [Holiday | Acc];
                 _ ->
                     Acc
             end,
    get_holiday_list(Rest, NewAcc).

%% @doc 获取指定基础ID活动
-spec get_holiday(pos_integer()|list()) -> undefined | #holiday{}.
get_holiday([]) -> undefined;
get_holiday([Bid | T]) ->
    case get_holiday(Bid) of
        undefined -> get_holiday(T);
        Holiday -> Holiday
    end;
get_holiday(Bid) when Bid >= 990000 andalso Bid < 9990000 ->
    case get('@is_role_process') of
        true ->
            case maps:get(Bid, get(?holiday_role_son_cache), undefined) of
                #{start_time := StartTime, end_time := EndTime, camp_id := CampId} ->
                    (holiday_role_data:get(CampId))#holiday{start_time = StartTime, end_time = EndTime, tbid = get_tbid(Bid)};
                _ -> undefined
            end;
        _ -> %% 非角色进程 其它管理进程
            do_get_holiday(holiday_role_data:bid_son(Bid), date:unixtime(), holiday_mgr:get_holiday_sec())
    end;
get_holiday(Bid) ->
    case ets:lookup(?ets_holiday, Bid) of
        [Holiday | _] -> Holiday;
        _ -> undefined
    end.
do_get_holiday([], _Now, _OffSec) ->
    undefined;
do_get_holiday([H | T], Now, OffSec) ->
    case do_get_holiday(H, Now, OffSec) of
        Holiday = #holiday{} -> Holiday;
        _ -> do_get_holiday(T, Now, OffSec)
    end;
do_get_holiday(Holiday = #holiday{start_time = ST, end_time = ET, bid = Bid}, Now, OffSec) when is_tuple(ST) andalso element(1, ST) =/= reg_day ->
    StartTime = date:parse_time(ST) - OffSec,
    EndTime = date:parse_time(ET) - OffSec,
    case StartTime =< Now andalso Now < EndTime of
        true -> Holiday#holiday{start_time = StartTime, end_time = EndTime, tbid = get_tbid(Bid)};
        _ -> undefined
    end;
do_get_holiday(CampId, Now, OffSec) when is_integer(CampId) ->
    do_get_holiday(holiday_role_data:get(CampId), Now, OffSec);
do_get_holiday(Unknow, _Now, _OffSec) ->
    ?ERR("未知的活动数据:~w", [Unknow]),
    undefined.

%% @doc 获取一个活动是否开启
-spec get_open_holiday(#role{}, list() | pos_integer()) -> undefined | #holiday{}.
get_open_holiday(Role, Bids) ->
    case get_open_holiday(Bids) of
        undefined -> undefined;
        Holiday ->
            case check_cond(Role, Holiday) of
                true -> Holiday;
                _ -> undefined
            end
    end.

%% @doc 获取一个正在开的活动
-spec get_open_holiday(list()|pos_integer()) -> undefined | #holiday{}.
get_open_holiday([]) -> undefined;
get_open_holiday([Bid | T]) ->
    case get_open_holiday(Bid) of
        undefined -> get_open_holiday(T);
        Holiday -> Holiday
    end;
get_open_holiday(Bid) ->
    Holiday = get_holiday(Bid),
    case is_open(Holiday) of
        true -> Holiday;
        _ -> undefined
    end.

%% @doc 获取同组tbid的活动列表
get_open_holiday_list([]) -> [];
get_open_holiday_list(Bids) ->
    get_open_holiday_list(Bids, []).
get_open_holiday_list([], Acc) -> lists:reverse(Acc);
get_open_holiday_list([Bid | T], Acc) ->
    NewAcc =
        case get_open_holiday(Bid) of
            undefined -> Acc;
            Holiday -> [Holiday | Acc]
        end,
    get_open_holiday_list(T, NewAcc).

%% @doc 根据活动Id获取活动配置
-spec get_holiday_data(CampId :: pos_integer()) -> undefined | #holiday{}.
get_holiday_data(CampId) ->
    case holiday_role_data:get(CampId) of
        Holiday = #holiday{} ->
            Holiday;
        _ ->
            case holiday_role_data:get_open(CampId) of
                Holiday = #holiday{} ->
                    Holiday;
                _ ->
                    undefined
            end
    end.

%% 判断活动条件
check_cond(_, #holiday{bid = Bid}) when Bid >= 990000 andalso Bid < 9990000 -> true; %% 加载活动时做了判断
check_cond(Role, #holiday{condition = Conds, bid = Bid}) ->
    case role_cond:check(Conds, Role) of
        true when Bid == ?hd_93030_partner_rebirth orelse Bid == ?hd_993030_partner_rebirth ->
            case var:get_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, 0) of
                ?true -> true;
                3 -> true;
                ?false ->
                    partner_lib:hase_partner_by_star(Role, 30507, 10);
                _ ->
                    false
            end;
        true -> true;
        {false, #condition{label = lev, val = NeedVal}} ->
            put(holiday_cond_lev, min(util:get(holiday_cond_lev, 9999), NeedVal)),
            false;
        {false, #condition{label = charge_sum, val = NeedVal}} ->
            put(holiday_cond_charge_sum, min(util:get(holiday_cond_charge_sum, 999999), NeedVal)),
            false;
        _ -> false
    end;
check_cond(_, _) -> true.

%% @doc 判断一个活动是否开启
-spec is_open(atom() | pos_integer() | #holiday{}) -> true | false.
is_open(undefined) -> false;
is_open(#holiday{start_time = StartTime, end_time = 0}) ->
    Now = date:unixtime(),
    Now >= StartTime;
is_open(#holiday{start_time = StartTime, end_time = EndTime}) ->
    Now = date:unixtime(),
    Now >= StartTime andalso Now =< EndTime;
is_open(Bid) when is_integer(Bid) ->
    is_open(get_holiday(Bid));
is_open(_) -> false.

%% @doc 获取活动状态
-spec open_state(#role{}, pos_integer() | #holiday{}) -> {false, non_neg_integer()} | {true, non_neg_integer()}.
open_state(Role, Holiday = #holiday{bid = Bid, start_time = StartTime, end_time = EndTime})->
    case check_cond(Role, Holiday) of
        true ->
            Now = date:unixtime(),
            IsOpen =
            case lists:member(Bid, ?id_list_forever_show_in_ui) of
                true ->
                    Now >= StartTime; %% true;
                false ->
                    case Now >= StartTime andalso (Now =< EndTime orelse EndTime =:= 0) of
                        true ->
                            case lists:member(Bid, ?id_list_filter_gain) of
                                true ->
                                    not holiday_rule:is_gain_reward(Role, Holiday);
                                _ -> true
                            end;
                        false -> false
                    end
            end,
            {IsOpen, util:if_true(IsOpen, EndTime, 0)};
        _ ->
            {false, 0}
    end;
open_state(Role, Bid) when is_integer(Bid)->
    open_state(Role, get_holiday(Bid));
open_state(_Role, _)->
    {false, 0}.

%% @doc 获取活动开启信息
-spec is_open_list(#role{}, list()) -> list().
is_open_list(Role, List) ->
    Fun = fun(Bid) ->
         {IsOpen, EndTime} = open_state(Role, Bid),
         {Bid, util:if_true(IsOpen, 1, 0), EndTime}
    end,
    [Fun(Bid) || Bid <- List].

%% @doc 根据基础ID获取总活动ID
get_total_id_by_bid(Bid) ->
    case get_holiday(Bid) of
        #holiday{total_id = TotalId} -> TotalId;
        _ -> 0
    end.

%% @doc 获取活动结束时间 弃用 请使用 get_tv_timeout
-spec get_end_time(#holiday{}) -> non_neg_integer().
get_end_time(#holiday{end_time = 0, total_id = 0}) -> 0;
get_end_time(#holiday{bid = Bid}) -> holiday_mgr:get_holiday_total_end_ms(get_holiday_type(Bid)).

%% @doc 获取子活动结束时间
-spec get_tv_timeout(#holiday{}) -> non_neg_integer().
get_tv_timeout(#holiday{end_time = 0, total_id = 0}) -> 0;
get_tv_timeout(#holiday{end_time = EndTime, total_id = 0}) -> EndTime + ?day_s(2); % 活动数据延长保存两天
get_tv_timeout(#holiday{bid = Bid, end_time = EndTime}) ->
    max(holiday_mgr:get_holiday_total_end_ms(get_holiday_type(Bid)), EndTime) + ?day_s(2). % 活动数据延长保存两天

%% @doc 重置活动值
reset_tv_timeout(Role = #role{m_var = #m_var{timeout_vars = TimeoutVars}, misc = #role_misc{reg_zero_time = RegZeroTime}}, Now) ->
    Time = RegZeroTime + ?day_s(10),
    case Now < Time of
        true ->
            reset_tv_timeout(Role, Time, TimeoutVars);
        false ->
            Role
    end.

reset_tv_timeout(Role, _Time, []) ->
    Role;
reset_tv_timeout(Role, Time, [{Key = {holiday, _}, {Timeout, Val}} | Rest]) ->
    NRole = case Timeout >= Time orelse Timeout =:= 0 of
                true -> Role;
                false ->
                    var:set_var(Role, {timeout, Time}, Key, Val)
            end,
    reset_tv_timeout(NRole, Time, Rest);
reset_tv_timeout(Role, Time, [_ | Rest]) ->
    reset_tv_timeout(Role, Time, Rest).

%% @doc 获取批定活动值
-spec get_holiday_value(#role{}, pos_integer()) -> non_neg_integer().
get_holiday_value(Role, Bid) ->
    case get_open_holiday(Bid) of
        undefined -> holiday_tv:init_val(Bid);
        #holiday{camp_id = CampId} ->
            get_tv_val(CampId, Bid, Role)
    end.

%% @doc 设置活动累加值
-spec set_holiday_value(#role{}, pos_integer(), Val::pos_integer()) -> #role{}.
set_holiday_value(Role, Bid, Val) ->
    case get_holiday(Bid) of
        undefined -> Role;
        Holiday = #holiday{camp_id = CampId} ->
            OldVal = get_tv_val(CampId, Bid, Role),
            ExpireSec = get_tv_timeout(Holiday),
            set_tv_val(CampId, Role, OldVal + Val, ExpireSec)
    end.

%% @doc 临时变量的命名规则 {holiday, id}
get_tv_name(CampId) ->
    {holiday, CampId}.

%% @doc 获取临时变量中的活动CampId
get_tv_camp_id(#role{m_var = #m_var{timeout_vars = TimeoutVars}}) ->
    [CampId || {{holiday, CampId}, _} <- TimeoutVars].

%% @doc 获取临时变量的值
-spec get_tv_val(pos_integer(), #role{}) -> any().
-spec get_tv_val(pos_integer(), pos_integer(), #role{}) -> any().

get_tv_val(CampId, Role) ->
    TvName = get_tv_name(CampId),
    case var:get_var(Role, timeout, TvName, undefined) of
        undefined -> undefined;
        Val ->
            case holiday_role_data:get(CampId) of
                Holiday = #holiday{} ->
                    {StartTime, EndTime} = holiday_role:parse_son_time(Holiday, Role),
                    Now = date:unixtime(),
                    case Now >= StartTime andalso (Now < EndTime orelse EndTime =:= 0) of
                        true -> Val;
                        _ -> undefined
                    end;
                _ ->
                    undefined
            end
    end.

get_tv_val(CampId, Bid, Role) ->
    TvName = get_tv_name(CampId),
    case var:get_var(Role, timeout, TvName, undefined) of
        undefined -> holiday_tv:init_val(Bid);
        Val -> Val
    end.

%% @doc 设置活动值 TimeOutMs 超时，秒
-spec set_tv_val(pos_integer(), #role{}, any(), pos_integer()) -> #role{}.
set_tv_val(CampId, Role, Data, TimeOutSec) ->
    TvName = get_tv_name(CampId),
    var:set_var(Role, {timeout, TimeOutSec}, TvName, Data).

%% 把奖励列表转成客户端显示需要的列表
-spec to_client_item(list()) -> list().
to_client_item(List) ->
    to_client_item_1(List, 0, []).
to_client_item(List, #role{career = Career}) ->
    to_client_item_1(List, Career, []).
to_client_item_1([], _RoleCareer, Rtn) -> lists:reverse(Rtn);
to_client_item_1([{career, Career, ItemBid, ItemNum, _Bind} | T], RoleCareer, Result) ->
    case Career =:= RoleCareer of
        true -> to_client_item_1(T, RoleCareer, [{ItemBid, ItemNum} | Result]);
        false -> to_client_item_1(T, RoleCareer, Result)
    end;
to_client_item_1([{ItemBid, Num} | T], RoleCareer, Rtn) ->
    to_client_item_1(T, RoleCareer, [{ItemBid, Num} | Rtn]);
to_client_item_1([{ItemBid, Num, _Bind} | T], RoleCareer, Rtn) ->
    to_client_item_1(T, RoleCareer, [{ItemBid, Num} | Rtn]).

%% @doc 活动数据转换成过期活动数据
to_expire_data(#holiday{bid = Bid, camp_id = CampId, ico = Ico, reward = Reward, start_time = ST, end_time = ET, mail_subject = MailSub, mail_content = MailCtn}) ->
    Map = #{bid => Bid, ico => Ico, reward => Reward, start_time => ST, end_time => ET, mail_subject => MailSub, mail_content => MailCtn},
    {CampId, Map}.

%% @doc 获取过期活动数据
get_expire_holiday(CampId) ->
    case ets:lookup(?holiday_expire_tab, CampId) of
        [{CampId, Data}] ->
            Bid = maps:get(bid, Data, 0),
            Ico = maps:get(ico, Data, <<>>),
            Reward = maps:get(reward, Data, []),
            ST = maps:get(start_time, Data, -1),
            ET = maps:get(end_time, Data, -1),
            MailSub = maps:get(mail_subject, Data, <<>>),
            MailCtn = maps:get(mail_content, Data, <<>>),
            #holiday{camp_id = CampId, bid = Bid, ico = Ico, reward = Reward, start_time = ST, end_time = ET, mail_subject = MailSub, mail_content = MailCtn};
        _ ->
            undefined
    end.

%% @doc 获取活动独立主城图标
get_main_ico(CampId) ->
    case holiday_role_data:main_ico(CampId) of
        {Ico, _} -> Ico;
        Ico1 when Ico1 > 0 ->
            Ico1;
        _ ->
            case holiday_role_data:open_ico(CampId) of
                {Ico, _} -> Ico;
                Ico2 when Ico2 > 0 ->
                    Ico2;
                _ ->
                    0
            end
    end.
