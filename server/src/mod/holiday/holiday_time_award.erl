%%----------------------------------------------------
%% 定时领奖（神明的新春祝福）
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_time_award).
-export([
    init/0
    ,zero_flush/1
    ,ready/1
    ,apply_start_timer/1
    ,apply_end_timer/1
    ,get_award/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_time_award.hrl").
-include("var.hrl").
-include("timer.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_time_award{}.
init() -> #m_holiday_time_award{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_time_award = MH = #m_holiday_time_award{camp_id = CampId}}) ->
    NewRole =
        case holiday_lib:get_open_holiday([?hd_3047_func_time_award, ?hd_93047_func_time_award, ?hd_993047_func_time_award]) of
            #holiday{camp_id = CampId} ->
                NRole1 = Role#role{m_holiday_time_award = MH#m_holiday_time_award{today_id = 0}},
                NRole2 = set_timer(NRole1),
                NRole2;
            #holiday{camp_id = NewCampId} ->
                NRole1 = Role#role{m_holiday_time_award = MH#m_holiday_time_award{camp_id = NewCampId, today_id = 0, id_list = [], ext = []}},
                NRole2 = set_timer(NRole1),
                NRole2;
            _ ->
                Role
        end,
    {ok, NewRole}.

%% @doc ready
-spec ready(#role{}) -> {ok, #role{}}.
ready(Role = #role{m_holiday_time_award = #m_holiday_time_award{}}) ->
    NewRole =
        case holiday_lib:get_open_holiday([?hd_3047_func_time_award, ?hd_93047_func_time_award, ?hd_993047_func_time_award]) of
            #holiday{} ->
                NRole1 = set_timer(Role),
                NRole1;
            _ ->
                Role
        end,
    {ok, NewRole}.

%% 推送图标或者设置定时
set_timer(Role) ->
    {StartTime, EndTime} = holiday_time_award_data:get_const(time_quantum),
    NowSecond = date:unixtime() - date:unixtime(zero),
    StartSecond = date:time_sec(StartTime),
    EndSecond = date:time_sec(EndTime),
    NRole = case NowSecond >= StartSecond andalso NowSecond < EndSecond of
                true ->
                    NNRole = push_ico(Role),
                    NNRole;
                _ ->
                    sys_conn:pack_send(16697, {?false, <<>>, 0, 0}),
                    Role
            end,
    ToStartTime = date:next_diff(StartTime),
    ToEndTime = date:next_diff(EndTime),
    Timer1 = #timer{id = time_award_start, timeout = ToStartTime * 1000, times = 1, m = ?MODULE, f = apply_start_timer, a = []},
    NRole1 = role_timer:set(Timer1, NRole),
    Timer2 = #timer{id = time_award_end, timeout = ToEndTime * 1000, times = 1, m = ?MODULE, f = apply_end_timer, a = []},
    NRole2 = role_timer:set(Timer2, NRole1),
    NRole2.

apply_start_timer(Role) ->
    NRole = push_ico(Role),
    {StartTime, _} = holiday_time_award_data:get_const(time_quantum),
    ToStartTime = date:next_diff(StartTime),
    Timer1 = #timer{id = time_award_start, timeout = ToStartTime * 1000, times = 1, m = ?MODULE, f = apply_start_timer, a = []},
    NRole1 = role_timer:set(Timer1, NRole),
    {ok, NRole1}.

apply_end_timer(Role) ->
    sys_conn:pack_send(16697, {?false, <<>>, 0, 0}),
    {_, EndTime} = holiday_time_award_data:get_const(time_quantum),
    ToEndTime = date:next_diff(EndTime),
    Timer2 = #timer{id = time_award_end, timeout = ToEndTime * 1000, times = 1, m = ?MODULE, f = apply_end_timer, a = []},
    NRole1 = role_timer:set(Timer2, Role),
    {ok, NRole1}.

%% 推送图标开启情况
push_ico(Role = #role{m_holiday_time_award = MH = #m_holiday_time_award{today_id = TodayId, id_list = IdList}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3047_func_time_award, ?hd_93047_func_time_award, ?hd_993047_func_time_award]) of
        #holiday{camp_id = CampId} ->
            case var:get_var(Role, day, ?var_day_award_time_flag, ?false) of
                ?false ->
                    NewTodayId = case TodayId =:= 0 of
                                     true ->
                                         AllIdList = holiday_time_award_data:get_award_list(CampId),
                                         Fun = fun(Id, Acc) ->
                                             case lists:keyfind(Id, 1, Acc) of
                                                 A when is_tuple(A) ->
                                                     Acc -- [A];
                                                 _ ->
                                                     Acc
                                             end
                                               end,
                                         AllIdList1 = lists:foldl(Fun, AllIdList, IdList),
                                         {Id, _} = util:rand_list(AllIdList1, 2),
                                         log:save(fire_time_award, {Role, util:fbin(?LS("触发的神明对话id：~w"), [Id])}),
                                         Id;
                                     _ ->
                                         TodayId
                                 end,
                    NewIdList = lists:umerge(IdList, [NewTodayId]),
                    sys_conn:pack_send(16697, {?true, <<>>, CampId, NewTodayId}),
                    NRole1 = Role#role{m_holiday_time_award = MH#m_holiday_time_award{today_id = NewTodayId, id_list = NewIdList}},
                    NRole1;
                _ ->
                    sys_conn:pack_send(16697, {?false, ?T("奖励已领取"), 0, 0}),
                    Role
            end;
        _ ->
            sys_conn:pack_send(16697, {?false, ?T("活动未开启"), 0, 0}),
            Role
    end.

%% @doc 领奖
get_award(Role = #role{m_holiday_time_award = #m_holiday_time_award{today_id = TodayId}}, Id) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3047_func_time_award, ?hd_93047_func_time_award, ?hd_993047_func_time_award]) of
        #holiday{} ->
            case var:get_var(Role, day, ?var_day_award_time_flag, ?false) of
                ?false ->
                    case TodayId =:= Id andalso Id =/= 0 of
                        true ->
                            Award = holiday_time_award_data:get_const(award),
                            GL = format:val_to_gain(Award, holiday_time_award),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, util:fbin(?LS("运营活动_定时领奖"), []), util:fbin(?LS("id:~w"), [Id])),
                                    NRole1 = var:set_var(NRole, day, ?var_day_award_time_flag, ?true),
                                    sys_conn:pack_send(16697, {?false, <<>>, 0, 0}),
                                    {ok, NRole1};
                                _ ->
                                    {false, ?T("领取出错")}
                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    sys_conn:pack_send(16697, {?false, <<>>, 0, 0}),
                    {false, ?T("奖励已领取")}
            end;
        _ ->
            sys_conn:pack_send(16697, {?false, <<>>, 0, 0}),
            {false, ?T("活动未开启")}
    end.





