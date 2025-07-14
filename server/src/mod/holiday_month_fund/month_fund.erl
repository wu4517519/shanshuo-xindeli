%%----------------------------------------------------
%% 月基金
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(month_fund).
-export([
    gm_day/5
    ,gm_open/2
    ,init/0
    ,fire/2
    ,zero_flush/1
    ,get_reward/2
    ,push_open_fund/1
    ,push_fund_status/2
    ,push_change_fund_status/1
    ,push_red_point/2
]).
-include("common.hrl").
-include("role.hrl").
-include("month_fund.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("activity.hrl").
-include("charge.hrl").
-include("var.hrl").
-include("role_misc.hrl").

%% @doc 设基金天数
gm_day(Role = #role{m_month_fund = MMonthFund = #m_month_fund{list = List}}, FundId, Day, GainNum, CardStatus) ->
    case lists:keyfind(FundId, #month_fund.id, List) of
        MonthFund = #month_fund{} ->
            NewMonthFund = MonthFund#month_fund{end_time = date:unixtime(zero) + ?day_s(Day), gain_num = GainNum, status = CardStatus},
            NewList = lists:keystore(FundId, #month_fund.id, List, NewMonthFund),
            NRole = Role#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}},
            push_open_fund(NRole),
            push_fund_status(NRole, FundId),
            {ok, NRole};
        _ ->
            notice:alert(?T("基金未激活")),
            {ok, Role}
    end.
%% @doc GM激活月基金
gm_open(Role = #role{lev = Lev, m_month_fund = MMonthFund = #m_month_fund{list = List}}, FundId) ->
    case lists:keyfind(FundId, #month_fund.id, List) of
        false ->
            EndTime = date:unixtime(zero) + ?day_s(?month_fund_days),
            OpenTimestamp = sys_env:get(open_timestamp),
            Now = date:unixtime(),
            GroupId = month_fund_data:fund_group({FundId, Lev, OpenTimestamp, Now}),
            NewMonthFund = #month_fund{id = FundId, end_time = EndTime, reward_group_id = GroupId, status = ?month_fund_status_reward},
            NewList = lists:keystore(FundId, #month_fund.id, List, NewMonthFund),
            NRole = Role#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}},
            push_fund_status(NRole, FundId),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% 初始化
init() -> #m_month_fund{}.

%% 激活月基金
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{lev = Lev, m_month_fund = MMonthFund = #m_month_fund{list = List}}, #{package_id := PackageId}) ->
    case month_fund_data:fund_info(PackageId) of
        FundId when is_integer(FundId) ->
            case month_card:is_activate(Role, ?charge_id_month_card1) of
                true ->
                    case lists:keyfind(FundId, #month_fund.id, List) of
                        false ->
                            EndTime = date:unixtime(zero) + ?day_s(?month_fund_days),
                            OpenTimestamp = sys_env:get(open_timestamp),
                            Now = date:unixtime(),
                            GroupId = month_fund_data:fund_group({FundId, Lev, OpenTimestamp, Now}),
                            ShowWay = show_way(Role),
                            NewMonthFund = #month_fund{id = FundId, end_time = EndTime, reward_group_id = GroupId, status = ?month_fund_status_reward, start_time = ShowWay},
                            NewList = lists:keystore(FundId, #month_fund.id, List, NewMonthFund),
                            Role1 = Role#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}},
                            NRole = var:set_list_val(Role1, other, ?var_other_month_fund_red_point, FundId, 1),  %% 增加红点显示
                            push_fund_status(NRole, FundId),
                            {ok, NRole};
                        _ ->
                            notice:alert(?T("月基金已激活，转换获得等额钻石")),
                            ?ERR("【~ts】在激活月基金【~w】后再次尝试激活", [Role#role.name, PackageId]),
                            {ok, Role}
                    end;
                _ ->
                    notice:alert(?T("至尊月卡未激活，转换获得等额钻石")),
                    ?ERR("【~ts】在未激活至尊月卡时尝试激活月基金【~w】", [Role#role.name, PackageId]),
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_month_fund = #m_month_fund{list = List}}) ->
    Role1 = reward(List, Role),
    NRole = overdue(Role1),
    push_open_fund(NRole),
    push_change_fund_status(NRole),
    {ok, NRole}.

%% 未领取的奖励通过邮件发放
reward([], Role) ->
    Role;
reward([MonthFund = #month_fund{id = FundId, end_time = EndTime, gain_num = GainNum} | Other], Role) ->
    Now = date:unixtime(),
    RestDay = util:if_true(Now >= EndTime, 0, (EndTime - date:unixtime(zero)) div ?day_s),
    From = GainNum + 1,
    To = ?month_fund_days - RestDay,
    ?DEBUG("[~ts]发放月基金Id:~w奖励:~w", [Role#role.name, FundId, {From, To}]),
    {ok, NRole} = do_reward(Role, MonthFund, From, To),
    push_fund_status(NRole, FundId),
    reward(Other, NRole).

do_reward(Role, MonthFund, From, To) when To >= From andalso From =< ?month_fund_days->
    {ok, NewRole, NewMonthFund} = mail(Role, MonthFund, From),
    do_reward(NewRole, NewMonthFund, From + 1, To);
do_reward(Role = #role{m_month_fund = MMonthFund = #m_month_fund{list = List}}, MonthFund = #month_fund{id = Id}, _, _) ->
    NewList = lists:keyreplace(Id, #month_fund.id, List, MonthFund),
    NewRole = Role#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}},
    {ok, NewRole}.

%% @doc 发放邮件奖励
mail(Role, MonthFund = #month_fund{id = FundId, reward_group_id = GroupId, gain_num = GainNum}, Num) ->
    Name = month_fund_data:fund_name(FundId),
    Rewards = month_fund_data:fund_reward({GroupId, Num}),
    {Assets, Items} = format:split_assets_items(Rewards),
    Title = util:fbin(?T("~ts返利"), [Name]),
    Content = util:fbin(?T("亲爱的冒险者大人，您购买的~ts，第~ts天返利奖励如下："), [Name, color:string(green, Num)]),
    Remark = util:fbin(?LS("超值基金=~w"), [FundId]),
    {ok, NewRole} = mail:add(Role, {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()}),
    NewMonthFund = MonthFund#month_fund{gain_num = GainNum + 1},
    {ok, NewRole, NewMonthFund}.

%% 过期的基金就去除掉
overdue(Role = #role{m_month_fund = MMonthFund = #m_month_fund{list = List}}) ->
    Now = date:unixtime(),
    NewList = [MonthFund#month_fund{status = ?month_fund_status_reward} || MonthFund = #month_fund{end_time = EndTime} <- List, EndTime > Now],
    Role#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}}.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    {false, 0};
is_open_time([{StartTime, EndTime} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Time2};
        _ ->
            is_open_time(Other, Now, Role)
    end.

%% 判断该基金当前是否开启
is_open(FundId, Role = #role{m_month_fund = #m_month_fund{list = List}}) ->
    OpenTime = month_fund_data:fund_open_time(FundId),
    case is_open_time(OpenTime, date:unixtime(), Role) of
        {true, _} -> true;
        _ -> lists:keymember(FundId, #month_fund.id, List)
    end.

%% 领取基金奖励
-spec get_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
get_reward(Role = #role{m_month_fund = MMonthFund = #m_month_fund{list = List}}, FundId) ->
    case lists:keyfind(FundId, #month_fund.id, List) of
        #month_fund{status = ?month_fund_status_gain} ->
            {false, ?T("奖励已领取，请明天再来哟！")};
        MonthFund = #month_fund{gain_num = GainNum, reward_group_id = GroupId, status = ?month_fund_status_reward} ->
            Rewards = month_fund_data:fund_reward({GroupId, GainNum + 1}),
            GL = format:val_to_gain(Rewards, month_fund),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    Val = month_fund_data:fund_val(FundId),
                    NewMonthFund = MonthFund#month_fund{status = ?month_fund_status_gain, gain_num = GainNum + 1},
                    NewList = lists:keystore(FundId, #month_fund.id, List, NewMonthFund),
                    NewRole = Role1#role{m_month_fund = MMonthFund#m_month_fund{list = NewList}},
                    push_fund_status(NewRole, FundId),
                    log:log_gain(GL, Role, NewRole, util:fbin("运营活动_月基金~w", [Val]), util:fbin("领取天数奖励~w", [GainNum + 1])),
                    {ok, NewRole}
            end;
        _ ->
            {false, ?T("请先激活该月基金")}
    end.

%% 推送基金状态
-spec push_fund_status(#role{}, pos_integer()) -> ok.
push_fund_status(Role = #role{lev = Lev, m_month_fund = #m_month_fund{list = List}}, FundId) ->
    case lists:keyfind(FundId, #month_fund.id, List) of
        #month_fund{status = Status, gain_num = GainNum, reward_group_id = GroupId, end_time = EndTime} ->
            GainNum1 = util:if_true(Status =:= ?month_fund_status_gain, GainNum, GainNum + 1),
            NewGainNum = util:if_true(GainNum1 > ?month_fund_days, ?month_fund_days, GainNum1),
            sys_conn:pack_send(24701, {FundId, NewGainNum, GroupId, EndTime, Status}),
            ok;
        _ ->
            OpenTime = month_fund_data:fund_open_time(FundId),
            {IsOpen, _} = is_open_time(OpenTime, date:unixtime(), Role),
            IsActivateMC = month_card:is_activate(Role, ?charge_id_month_card1),
            OpenTimestamp = sys_env:get(open_timestamp),
            Now = date:unixtime(),
            GroupId = month_fund_data:fund_group({FundId, Lev, OpenTimestamp, Now}),
            Status = util:if_true(IsOpen andalso IsActivateMC, ?month_fund_status_none, ?month_fund_status_ban),
            sys_conn:pack_send(24701, {FundId, 0, GroupId, 0, Status}),
            ok
    end.

%% 推送当前开放的
-spec push_open_fund(#role{}) -> ok.
push_open_fund(Role= #role{m_month_fund = #m_month_fund{list = FundList}}) ->
    List = month_fund_data:fund_list(),
    Now = date:unixtime(),
    Fun = fun(FundId, {Acc, TimeAcc}) ->
            case lists:keyfind(FundId, #month_fund.id, FundList) of
                #month_fund{status = Status, start_time = ShowWay} -> {[{FundId, Status, ShowWay} | Acc], [{ShowWay, 0} | TimeAcc]};
                _ ->
                    OpenTime = month_fund_data:fund_open_time(FundId),
                    case is_open_time(OpenTime, Now, Role) of
                        {true, EndTime} ->
                            Status = util:if_true(month_card:is_activate(Role, ?charge_id_month_card1), ?month_fund_status_none, ?month_fund_status_ban),
                            ShowWay = show_way(Role),
                            {[{FundId, Status, ShowWay}|Acc], [{ShowWay, EndTime}|TimeAcc]};
                        _ -> {Acc, TimeAcc}
                    end
            end
        end,
    {OpenList, EndTimeList} = lists:foldl(Fun, {[], []}, List),
    case OpenList of
        [] ->
            activity_self:set_activity(?activity_month_fund, ?activity_status_end, []);
        _ ->
            NewEndTime = case [EndTime|| {_, EndTime} <- EndTimeList, EndTime =/= 0] of
                             EL = [_ | _] -> lists:min(EL);
                             _ -> 0
                         end,
            activity_self:set_activity(?activity_month_fund, ?activity_status_start, [NewEndTime])
    end,
%%    case lists:keyfind(1, 3, OpenList) of
%%        false ->
%%            activity_self:set_activity(?activity_month_fund, ?activity_status_end, []);
%%        _ ->
%%            NewEndTime = case [EndTime|| {1, EndTime}<- EndTimeList, EndTime =/= 0] of
%%                             EL = [_ | _] -> lists:min(EL);
%%                             _ -> 0
%%                         end,
%%            case NewEndTime > 0 of
%%                true ->
%%                    activity_self:set_activity(?activity_month_fund, ?activity_status_start, [NewEndTime - Now]);
%%                _ ->
%%                    activity_self:set_activity(?activity_month_fund, ?activity_status_start, [])
%%            end
%%    end,
    sys_conn:pack_send(24700, {OpenList}),
    ok.

%% 推送当前开启的基金变化状态
-spec push_change_fund_status(#role{}) -> ok.
push_change_fund_status(Role) ->
    List = month_fund_data:fund_list(),
    [push_fund_status(Role, FundId) || FundId <- List, is_open(FundId, Role)],
    ok.

%% 月基金显示的位置
show_way(Role) -> ?true.
%%    RegDay = role_lib:get_reg_days(Role),
%%    util:if_true(RegDay < 7, 1, 0).  %% 注册天数小于7天的显示为图标，否则在福利里

%% 显示基金提示红点
push_red_point(Role = #role{misc = #role_misc{reg_zero_time = RegZeroTime}, m_month_fund = #m_month_fund{list = FundList}}, 0) ->
    PointList = var:get_var(Role, other, ?var_other_month_fund_red_point, []),
    Now = date:unixtime(),
    ShowPointTime = RegZeroTime + ?day_s(7),
    Fun = fun(FundId, Acc) ->
            IsOpen = lists:keymember(FundId, #month_fund.id, FundList),
            case lists:keyfind(FundId, 1, PointList) of
                _ when IsOpen ->  %% 正在激活状态的不显示提示红点
                    [{FundId, 0} | Acc];
                {_, 1} ->  %% 每次过期后第一次要显示红点
                    [{FundId, 1} | Acc];
                false when Now >= ShowPointTime ->  %% 7天后首次移动到福利要显示红点
                    [{FundId, 1} | Acc];
                _ ->
                    [{FundId, 0} | Acc]
            end
        end,
    Points = lists:foldl(Fun, [], month_fund_data:fund_list()),
    sys_conn:pack_send(24703, {Points}),
    ok;
push_red_point(Role = #role{m_month_fund = #m_month_fund{list = FundList}}, FundId) ->
    PointList = var:get_var(Role, other, ?var_other_month_fund_red_point, []),
    IsOpen = lists:keymember(FundId, #month_fund.id, FundList),
    case lists:member(FundId, month_fund_data:fund_list()) of
        true ->
            case lists:keyfind(FundId, 1, PointList) of
                _ when IsOpen ->  %% 在激活时由于不显示提醒红点，所以也不取消
                    ok;
                _ ->
                    NRole = var:set_list_val(Role, other, ?var_other_month_fund_red_point, FundId, 0),
                    push_red_point(NRole, 0),
                    {ok, NRole}
            end;
        _ ->
            ok
    end.