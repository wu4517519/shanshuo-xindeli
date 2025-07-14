%%----------------------------------------------------
%% 萌新福利活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(welfare).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,get_info/1
    ,get_award/2
    ,fire/1
]).
-include("common.hrl").
-include("role.hrl").
-include("welfare.hrl").
-include("activity.hrl").
-include("login_days.hrl").
-include("dungeon.hrl").
-include("month_card.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 初始化
init() -> #m_welfare{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role) ->
    {ok, NewRole} = login(Role),
    get_info(NewRole),
    {ok, NewRole}.

%% @doc 登陆
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_welfare = MW = #m_welfare{statue = State, quese_list = L}}) ->
    case check_open(Role) of
        {true, EndTime} ->
            NewL = do_ref(Role, welfare_data:list(), L, []),
            NewState = calc_state(State, NewL),
            NRole = Role#role{m_welfare = MW#m_welfare{statue = NewState, quese_list = NewL}},
            case close_ico(NRole) of
                close -> skip;
                _ ->
                    activity_self:set_activity(?activity_first_welfare, ?activity_status_start, [EndTime])
            end,
            {ok, NRole};
        _ ->
            case [Id || {Id, _, Status} <- L, Status == ?welfare_state_award] == [] andalso State =/= ?welfare_state_award of
                true ->
                    {ok, Role};
                _ ->
                    Fun = fun({Id, Val, Status}, {Acc1, Acc2}) ->
                        case welfare_data:get_award(Id) of
                            Award = [_|_] when Status == ?welfare_state_award ->
                                {Acc1 ++ Award, [{Id, Val, ?welfare_state_finish} | Acc2]};
                            _ ->
                                {Acc1, [{Id, Val, ?welfare_state_finish} | Acc2]}
                        end
                    end,
                    {MailItem1, NewL} = lists:foldl(Fun, {[], []}, L),
                    MailItem2 = case State == ?welfare_state_award of
                                    true -> welfare_data:get_constant(award);
                                    _ -> []
                                end,
                    MailItem = MailItem2 ++ MailItem1,
                    NRole = Role#role{m_welfare = MW#m_welfare{statue = ?welfare_state_finish, quese_list = NewL}},
                    activity_self:set_activity(?activity_first_welfare, ?activity_status_end, []),
                    case MailItem == [] of
                        true ->
                            {ok, NRole};
                        _ ->
                            {Assets, Items} = format:split_assets_items(MailItem),
                            {ok, NewRole} = mail:add(NRole, {?T("限时招募"), ?T("亲爱的冒险者大人，这是您的限时招募未领取奖励，请查收"), Assets, Items, ?T("限时招募"), ?day_s + date:unixtime()}),
                            {ok, NewRole}
                    end
            end
    end.
do_ref(_Role, [], _L, L2) -> L2;
do_ref(Role, [Id|Other], L, L2) ->
    case lists:keyfind(Id, 1, L) of
        {_, Val, State} when State == ?welfare_state_finish ->
            do_ref(Role, Other, L, [{Id, Val, State} | L2]);
        {_, Val, State} when State == ?welfare_state_award ->
            case check_finish(Role, Id) of
                {_, _, ?welfare_state_finish} ->
                    do_ref(Role, Other, L, [{Id, Val, ?welfare_state_finish} | L2]);
                _ ->
                    do_ref(Role, Other, L, [{Id, Val, State} | L2])
            end;
        _ ->
            {Id, Val, State} = check_finish(Role, Id),
            do_ref(Role, Other, L, [{Id, Val, State} | L2])
    end.

%% 判断任务状态
check_finish(Role, Id) when is_integer(Id) ->
    Cond = welfare_data:get_cond(Id),
    {Val, State} = check_finish(Role, Cond),
    {Id, Val, State};
check_finish(#role{m_login_days = #m_login_days{status_list = StatusList}}, {login_days, Day}) ->
    case lists:keyfind(Day, 1, StatusList) of
        {Day, ?login_days_status_act} -> {0, ?welfare_state_award};
        {Day, ?login_days_status_gain} -> {0, ?welfare_state_finish};
        _ ->  {0, ?welfare_state_none}
    end;
check_finish(#role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId, ext_reward = Reward}}, {dungeon_id, DunId, QuestId}) ->
    DunNum = case dungeon_data:get(MaxDunId) of
        #dungeon_data{floor = Floor} -> Floor;
        _ -> 0
    end,
    case lists:member(QuestId, Reward) of
        true -> {DunId, ?welfare_state_finish};
        _ ->
            case DunNum >= DunId of
                true -> {DunId, ?welfare_state_award};
                _ -> {DunNum, ?welfare_state_none}
            end
    end;
check_finish(#role{m_month_card = #m_month_card{card1_status = Statue}}, {month_card, 1})
    when Statue == ?month_card_status_reward orelse Statue == ?month_card_status_all -> {0, ?welfare_state_award};
check_finish(#role{m_month_card = #m_month_card{card2_status = Statue}}, {month_card, 2})
    when Statue == ?month_card_status_reward orelse Statue == ?month_card_status_all -> {0, ?welfare_state_award};
check_finish(_Role, _Cond) -> {0, ?welfare_state_none}.

%% @doc 计算奖励新状态
calc_state(?welfare_state_none, L) ->
    case [State || {_, _, State}<- L, State == ?welfare_state_none] of
        [] -> ?welfare_state_award;
        _ -> ?welfare_state_none
    end;
calc_state(State, _L) -> State.

%% @doc 请求信息
-spec get_info(#role{}) -> ok.
get_info(Role = #role{lev = Lev, m_welfare = #m_welfare{statue = State, quese_list = QueseList}}) when Lev >= 10 ->
    EndTime =
    case check_open(Role) of
        {true, EndTimeT} -> EndTimeT;
        _ -> 0
    end,
    sys_conn:pack_send(25100 , {State, QueseList, EndTime});
get_info(_Role) -> ok.

%% @doc 领取奖励
-spec get_award(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
get_award(#role{m_welfare = #m_welfare{statue = ?welfare_state_finish}}, 0) -> {false, ?T("奖励已领取！")};
get_award(#role{m_welfare = #m_welfare{statue = ?welfare_state_none}}, 0) -> {false, ?T("奖励未达成！")};
get_award(Role, 0) ->
    case check_open(Role) of
        {true, _} ->
            Award = welfare_data:get_constant(award),
            Gain = format:val_to_gain(Award, welfare_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole = #role{m_welfare = MW}} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_限时招募"), ?T("领取最终奖励")),
                    NewRole = NRole#role{m_welfare = MW#m_welfare{statue = ?welfare_state_finish}},
                    close_ico(NewRole),
                    get_info(NewRole),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end;
get_award(Role = #role{m_welfare = #m_welfare{quese_list = QueseList}}, Id) ->
    case check_open(Role) of
        {true, _} ->
            case lists:keyfind(Id, 1, QueseList) of
                {_, _, ?welfare_state_finish} -> {false, ?T("奖励已领取！")};
                {_, _, ?welfare_state_none} -> {false, ?T("奖励未达成！")};
                {_, Val, ?welfare_state_award} ->
                    case welfare_data:get_award(Id) of
                        Award = [_|_] ->
                            Gain = format:val_to_gain(Award, welfare_award),
                            case role_gain:do_notice(Role, Gain) of
                                {ok, NRole = #role{m_welfare = MW = #m_welfare{quese_list = QueseList2}}} ->
                                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_限时招募"), util:fbin(?T("领取奖励~w"), [Id])),
                                    NewL = lists:keystore(Id, 1, QueseList2, {Id, Val, ?welfare_state_finish}),
                                    NewRole = NRole#role{m_welfare = MW#m_welfare{quese_list = NewL}},
                                    close_ico(NewRole),
                                    get_info(NewRole),
                                    {ok, NewRole};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        _ ->
                            {false, ?T("该任务暂无奖励")}
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.

%% @doc 触发 任务数据少 直接执行数据修正
fire(Role = #role{m_welfare = MW = #m_welfare{statue = State, quese_list = L}}) ->
    case check_open(Role) of
        {true, _} ->
            NewL = do_ref(Role, welfare_data:list(), L, []),
            NewState = calc_state(State, NewL),
            NRole = Role#role{m_welfare = MW#m_welfare{statue = NewState, quese_list = NewL}},
            get_info(NRole),
            close_ico(NRole),
            NRole;
        _ ->
            Role
    end.

%% @doc 判断活动图标关闭
close_ico(#role{m_welfare = #m_welfare{statue = State, quese_list = L}}) ->
    case [Status || {_, _, Status}<- L, Status =/= ?welfare_state_finish] of
        [] when State == ?welfare_state_finish ->
            activity_self:set_activity(?activity_first_welfare, ?activity_status_end, []),
            close;
        _ -> ok
    end.

%% @doc 判断活动是否开启
check_open(#role{reg_time = RegTime}) ->
    RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
    MinRegDay = welfare_data:get_constant(min_reg_day),
    MaxRegDay = welfare_data:get_constant(max_reg_day),
    OpenTimestamp = sys_env:get(open_timestamp),
    LimitOpenTimestamp = date:parse_time(welfare_data:get_constant(limit_open_srv_date)),
    case RegDay >= MinRegDay andalso RegDay =< MaxRegDay andalso OpenTimestamp < LimitOpenTimestamp of
        true ->
            EndTime = date:unixtime() + date:now_diff(MaxRegDay - RegDay, {23,59,59}),
            {true, EndTime};
        _ ->
            false
    end.