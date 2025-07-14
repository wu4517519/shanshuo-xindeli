%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 签到
%%% @end
%%% Created : 10 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(checkin).

%% API
-export([
         init/0
         , flush/1
         , info/1
         , reward/1
         , push/1
         , login/1
         , check_status/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("vip.hrl").
-include("checkin.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% 状态枚举类型定义
-type checkin_status() :: ?checkin_status_none | ?checkin_status_gain | ?checkin_status_charge_gain.

%%%===================================================================
%%% GM
%%%===================================================================
-export([gm_day/2, gm_status/2, gm_time/2]).

%% @doc 设置天数
-spec gm_day(#role{}, Day :: integer()) -> {ok, #role{}}.
gm_day(Role = #role{m_checkin = MCheckin}, Day) ->
    role:redirect(Role, 14100, {}),
    {ok, Role#role{m_checkin = MCheckin#m_checkin{day = max(Day - 1, 0), status = ?checkin_status_none}}}.

%% @doc 设置状态
-spec gm_status(#role{}, Status :: checkin_status()) -> {ok, #role{}}.
gm_status(Role = #role{m_checkin = MCheckin}, Status) ->
    {ok, Role#role{m_checkin = MCheckin#m_checkin{status = Status}}}.

%% @doc 设置时间
-spec gm_time(#role{}, Unixtime :: integer()) -> {ok, #role{}}.
gm_time(Role = #role{m_checkin = MCheckin}, Time) ->
    {ok, Role#role{m_checkin = MCheckin#m_checkin{last_time = Time}}}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_checkin{}.
init() -> #m_checkin{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}} | ok.
login(Role) ->
    Role1 = repair_4_4(Role),
    check_status(Role1).

%% @doc 检查状态
-spec check_status(#role{}) -> {ok, #role{}} | ok.
check_status(all) ->
    role_group:apply(world, {?MODULE, check_status, []});
check_status(Role = #role{m_checkin = MCheckin = #m_checkin{status = Status, last_time = LastTime}}) ->
    case date:is_today(LastTime) of
        false ->
            case Status =/= ?checkin_status_none of
                true ->
                    NRole = Role#role{m_checkin = MCheckin#m_checkin{status = ?checkin_status_none}},
                    {ok, NRole};
                false -> {ok, Role}
            end;
        true -> {ok, Role}
    end;
check_status(Rid) ->
    role_lib:cast(by_id, Rid, {?MODULE, check_status, []}),
    ok.

repair_4_4(Role = #role{m_checkin = MCheckIn = #m_checkin{last_time = LastTime, day = Day}, reg_time = RegTime}) ->
    Time_4_4 = 1585929600,
    Time_4_5 = 1585929600 + 86400,
    Now = date:unixtime(),
    case var:get_var(Role, other, ?var_other_checkin_4_4, 0) of 
        0 when LastTime < Time_4_5 andalso RegTime < Time_4_5 andalso Now >= Time_4_5 ->
            case check_same_month(Role) of
                {true, Month = 4} ->
                    case LastTime >= Time_4_4 andalso LastTime < Time_4_5 of 
                        true -> %% 4月4号有签到
                            case checkin_data:get({Month, Day}) of
                                #checkin_data{rewards = Items0} ->
                                    Items = item_lib:merge(Items0, Items0),
                                    {ok, Role1} = mail:add(Role, {?T("特殊维护的月签补偿"), ?T("尊敬的冒险者：
        您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日。现已对无法当日签到的冒险者执行自动签到，签到奖励将以邮件形式发放（双倍发放），请您查收。给您带来不便敬请谅解，祝您游戏愉快！"), [], Items, ?T("特殊维护的月签补偿"), ?day_s + date:unixtime()}),
                                    ?INFO("角色[~ts]补尝签到奖励:day=~w, items=~w, last_time=~w 4号有签到", [Role#role.name, {Month,Day}, Items, LastTime]),
                                    var:set_var(Role1, other, ?var_other_checkin_4_4, 1);
                                _ ->
                                    Role 
                            end;
                        _ ->
                            case checkin_data:get({Month, Day + 1}) of
                                #checkin_data{rewards = Items0} ->
                                    Items = item_lib:merge(Items0, Items0),
                                    {ok, Role1} = mail:add(Role, {?T("特殊维护的月签补偿"), ?T("尊敬的冒险者：
        您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日。现已对无法当日签到的冒险者执行自动签到，签到奖励将以邮件形式发放（双倍发放），请您查收。给您带来不便敬请谅解，祝您游戏愉快！"), [], Items, ?T("特殊维护的月签补偿"), ?day_s + date:unixtime()}),
                                    ?INFO("角色[~ts]补尝签到奖励:day=~w, items=~w, last_time=~w 4号没有签到", [Role#role.name, {Month,Day}, Items, LastTime]),
                                    Role2 = var:set_var(Role1, other, ?var_other_checkin_4_4, 2),
                                    Role2#role{m_checkin = MCheckIn#m_checkin{day = Day + 1}}; %% 4号没有签到过 增加一天天数
                                _ ->
                                    Role
                            end
                    end;
                _ ->
                    Role 
            end;
        _ ->
            Role 
    end.

%% @doc 推送可签到
-spec push(#role{}) -> ok.
push(Role) ->
    case point_checkin(Role, []) of
        [] ->
            ok;
        _ ->
            %% sys_conn:pack_send(20112, {?BUILDING_CHURCH, 1}),
            ok
    end.

%% @doc 零点刷新
-spec flush(#role{}) -> #role{}.
flush(Role = #role{m_checkin = MCheckIn}) ->
    NMCheckIn =
        case check_same_month(Role) of
            {false, _} ->
                MCheckIn#m_checkin{day = 0, last_time = 0};
            _ ->
                MCheckIn
        end,
    %% sys_conn:pack_send(20112, {?BUILDING_CHURCH, 1}),
    Role#role{m_checkin = NMCheckIn#m_checkin{status = ?checkin_status_none}}.

%% @doc 签到信息
-spec info(#role{}) -> {Day :: integer(), Status :: checkin_status()}.
info(#role{m_checkin = #m_checkin{day = Day, status = Status}}) ->
    {Day, Status}.

%% @doc 领取签到奖励
-spec reward(#role{}) -> {ok, #role{}} | {false, Msg :: binary()}.
reward(Role = #role{m_checkin = #m_checkin{status = ?checkin_status_gain, day = Day}}) ->
    case check_same_month(Role) of
        {true, Month} ->
            case checkin_data:get({Month, Day}) of
                Data = #checkin_data{rewards = [_ | _]} ->
                    case charge_lib:is_daily_charge(Role) of
                        true ->
                            %% sys_conn:pack_send(20112, {?BUILDING_CHURCH, 0}),
                            do_reward(Role, ?checkin_status_charge_gain, Data);
                        false ->
                            {false, ?T("没有可以领取的签到奖励")}
                    end;
                Data = #checkin_data{} ->
                    ?ERR("[~ts]无法领取签到奖励:~w", [Role#role.name, Data]),
                    {false, ?T("没有可以领取的签到奖励")};
                Err ->
                    ?ERR("[~ts]没有对应的[Month:~w][Day:~w]签到奖励[Err:~w]", [Role#role.name, Month, Day, Err]),
                    {false, ?T("没有可以领取的签到奖励")}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
reward(Role = #role{m_checkin = #m_checkin{day = Day, status = ?checkin_status_none}}) ->
    case check_same_month(Role) of
        {true, Month} ->
            case checkin_data:get({Month, Day + 1}) of
                Data = #checkin_data{rewards = [_ | _]} ->
                    case charge_lib:is_daily_charge(Role) of
                        false ->
                            %% sys_conn:pack_send(20112, {?BUILDING_CHURCH, 0});
                            skip;
                        _ ->
                            ok
                    end,
                    do_reward(Role, ?checkin_status_gain, Data);
                Data = #checkin_data{} ->
                    ?ERR("[~ts]无法领取签到奖励:~w", [Role#role.name, Data]),
                    {false, ?T("没有可以领取的签到奖励")};
                Err ->
                    ?ERR("[~ts]没有对应的[Month:~w][Day:~w]签到奖励[Err:~w]", [Role#role.name, Month, Day, Err]),
                    {false, ?T("没有可以领取的签到奖励")}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
reward(#role{m_checkin = #m_checkin{status = ?checkin_status_charge_gain}}) ->
    {false, ?T("您已领取过今日的奖励了")};
reward(#role{m_checkin = #m_checkin{day = Day, status = Status}, name = Name}) ->
    ?ERR("[~ts]状态[status:~w]有误，无法领取签到[Day:~w]奖励", [Name, Status, Day]),
    {false, ?T("无法领取签到奖励")}.

do_reward(Role = #role{m_checkin = MCheckIn = #m_checkin{day = Day, status = Status}}, NewStatus,
          Data = #checkin_data{rewards = Rewards, gain_reward = GainType, month = Month}
    ) ->
    NRole = case GainType of
                ?checkin_gain_normal ->
                    GainOpt = #gain_loss_opts{gain_tag = ?T("签到成功，获得")},
                    Gains = format:val_to_gain(Rewards, make_checkin),
                    case role_gain:do_notice(Role, Gains, GainOpt) of
                        {ok, GainRole} ->
                            LogMsg = util:fbin("签到奖励[month:~w][day:~w][status:~w][NewStatus:~w]", [Month, Day, Status, NewStatus]),
                            log:log_gain(Gains, Role, GainRole, ?LS("30日签到"), LogMsg),
                            GainRole;
                        _ ->
                            mail_reward(Role, NewStatus, Data),
                            Role
                    end;
                _ ->
                    mail_reward(Role, NewStatus, Data),
                    Role
            end,
    Now = date:unixtime(),
    NewMCheckIn = case Status of
                      ?checkin_status_none ->
                          MCheckIn#m_checkin{day = Day + 1, status = NewStatus, last_time = Now};
                      _ ->
                          MCheckIn#m_checkin{status = NewStatus}
                  end,
    NRole2 = case Status of
                 ?checkin_status_none ->
                     role_trigger:fire(#evt_checkin{now = Now}, NRole);
                 _ ->
                     NRole
             end,
    NewRole = NRole2#role{m_checkin = NewMCheckIn},
    {ok, NewRole}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 获取月份
%% month(#role{m_checkin = #m_checkin{last_time = LastTime}}) ->
%%     {_Year, Month} = year_month(LastTime),
%%     Month.

%% @doc 检查同一月份
check_same_month(#role{m_checkin = #m_checkin{last_time = LastTime}}) ->
    {Y, M} = year_month(LastTime),
    {Year, Month, _Day} = erlang:date(),
    case Month =:= M andalso Year =:= Y of
        true -> {true, M};
        _ -> {false, ?T("签到月份不要一致")}
    end.

%% 获取年月
year_month(0) ->
    {Year, Month, _Day} = erlang:date(),
    {Year, Month};
year_month(LastTime) ->
    {{Y, M, _D}, _} = date:seconds_to_datetime(LastTime),
    {Y, M}.

%% @doc 邮件奖励
mail_reward(Role = #role{m_checkin = #m_checkin{status = Status}}, NewStatus, #checkin_data{rewards = Rewards, month = Month, day = Day}) ->
    Content = ?T("亲爱的玩家，这是你的签到奖励，请及时领取，逾期将消失！"),
    {Assets, Items} = format:split_assets_items(Rewards),
    LogMsg = util:fbin("签到奖励[month:~w][day:~w][status:~w][NewStatus:~w]", [Month, Day, Status, NewStatus]),
    Mail = {?T("签到奖励"), Content, Assets, Items, LogMsg},
    mail:send(Role, Mail),
    notice:alert(Role, ?T("签到成功，请查收邮件")),
    ok.

%% @doc 断线重连是否标点
point_checkin(_Role, L) ->
    L.
