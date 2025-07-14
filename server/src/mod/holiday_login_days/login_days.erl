%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 七天登录
%%% @end
%%% Created :  9 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(login_days).

%% API
-export([
         login/1
         ,info/1
         ,reward/2
         ,flush/1
         ,init/0
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("login_days.hrl").
-include("activity.hrl").
-include("login.hrl").
-include("role_misc.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_login_days{}.
init() -> #m_login_days{type = 1}.

%% 获取配置文件
get_mod(#role{m_login_days = #m_login_days{type = Type}}) ->
    get_mod(Type);
get_mod(1) -> login_days_new_data;
get_mod(_) -> login_days_data.

%% @doc 登录
-spec login(#role{}) -> #role{}.
login(Role) ->
    LoginDay = var:get_var(Role, day, ?var_day_login_days, 0),
    Mod = get_mod(Role),
    MaxDay = Mod:max_day(),
    case LoginDay > 0 of
        true ->
            case LoginDay >= MaxDay of
                false -> open_ico(Role);
                true ->
                    case is_all_gain(Role) of
                        false -> open_ico(Role);
                        _ -> ok
                    end
            end,
            Role;
        false ->
            MaxLoginDay = calc_max_login_day(Role),
            case MaxLoginDay > MaxDay of
                false ->
                    open_ico(Role),
                    add_status(Role, MaxLoginDay);
                true ->
                    case is_all_gain(Role) of
                        false ->
                            open_ico(Role),
                            add_status(Role, MaxDay);
                        _ -> Role
                    end
            end
    end.

%% @doc 零点刷新
-spec flush(#role{}) -> #role{}.
flush(Role) ->
    MaxLoginDay = calc_max_login_day(Role),
    Mod = get_mod(Role),
    MaxDay = Mod:max_day(),
    case MaxLoginDay > MaxDay of
        false ->
            NewRole = add_status(Role, MaxLoginDay),
            push_status(NewRole),
            NewRole;
        true ->
            close_ico(Role),
            Role
    end.

%% @doc 信息
-spec info(#role{}) -> [{Day :: integer(), Status :: integer()}].
info(#role{m_login_days = #m_login_days{status_list = StatusList, type = Type}}) ->
    {StatusList, Type}.

%% @doc 领取奖励
-spec reward(#role{}, Day :: integer()) -> {ok, binary(), #role{}} | {false, binary()}.
reward(Role = #role{m_login_days = #m_login_days{status_list = StatusList}}, Day) ->
    Mod = get_mod(Role),
    case Mod:get(Day) of
        #{rewards := Rewards} ->
            case lists:keyfind(Day, 1, StatusList) of
                {Day, ?login_days_status_act} ->
                    Gains = format:val_to_gain(Rewards, make_login_days),
                    case role_gain:do_notice(Role, Gains) of
                        {ok, GainRole} ->
                            NewStatusList = lists:keystore(Day, 1, StatusList, {Day, ?login_days_status_gain}),
                            NewRole = set_status_list(GainRole, NewStatusList),
                            close_ico(NewRole),
                            log:log_gain(Gains, Role, NewRole, ?log_login_days, util:fbin("领取七天登录奖励:~w", [Day])),
                            NewRole2 = welfare:fire(NewRole),
                            NewRole3 = role_trigger:fire([#evt_login_days_reward{day = Day}], NewRole2),
                            {ok, <<>>, NewRole3};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法获取奖励")}
                    end;
                {Day, ?login_days_status_gain} ->
                    {false, ?T("您已领取过此天数的奖励")};
                _ ->
                    {false, ?T("未达到领取奖励的相应登录天数")}
            end;
        _ ->
            {false, ?T("没有可以领取的天数奖励")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 推送状态列表
push_status(Role = #role{m_login_days = #m_login_days{status_list = StatusList, type = Type}}) ->
    role:pack_send(Role, 21100, {StatusList, Type}),
    ok.

%% @doc 设置状态列表
set_status_list(Role = #role{m_login_days = MLoginDays}, NStatusList) ->
    NewMLoginDays = MLoginDays#m_login_days{status_list = NStatusList},
    Role#role{m_login_days = NewMLoginDays}.

%% @doc 设置当前登录天数变量
set_login_day_var(Role, LoginDay) ->
    var:set_var(Role, day, ?var_day_login_days, LoginDay).

%% @doc 开放图标
open_ico(Role) ->
    case get_mod(Role) of
        login_days_new_data ->
            activity_self:set_activity(?activity_new_login_days, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_login_days, ?activity_status_start, [])
    end,
    ok.

%% @doc 关闭图标
close_ico(Role) ->
    case is_all_gain(Role) of
        true ->
            case get_mod(Role) of
                login_days_new_data ->
                    activity_self:set_activity(?activity_new_login_days, ?activity_status_end, []);
                _ ->
                    activity_self:set_activity(?activity_login_days, ?activity_status_end, [])
            end;
        false ->
            skip
    end,
    ok.

%% @doc 是否所有奖励已领取
is_all_gain(#role{m_login_days = #m_login_days{type = Type, status_list = StatusList}}) ->
    Mod = get_mod(Type),
    List = Mod:days(),
    is_all_gain(List, StatusList).

is_all_gain([], _StatusList) -> true;
is_all_gain([Day | Rest], StatusList) ->
    case lists:keyfind(Day, 1, StatusList) of
        {Day, ?login_days_status_gain} ->
            is_all_gain(Rest, StatusList);
        _ ->
            false
    end.

%% @doc 计算当前最大登录天数
calc_max_login_day(#role{misc = #role_misc{reg_zero_time = RegZeroTime}}) ->
    Now = date:unixtime(),
    date:day_diff(RegZeroTime, Now) + 1.

%% @doc 增加七天登录可领取状态
add_status(Role = #role{m_login_days = MLoginDays = #m_login_days{status_list = StatusList}}, NewLoginDay) ->
    MaxStatusDay =
        case lists:reverse(lists:keysort(1, StatusList)) of
            [{MaxDay, _} | _] ->
                MaxDay;
            _ -> 0
        end,
    Mod = get_mod(Role),
    NewStatusList = do_add_status(StatusList, MaxStatusDay, NewLoginDay, Mod),
    NewMLoginDays = MLoginDays#m_login_days{status_list = NewStatusList},
    StatusRole = Role#role{m_login_days = NewMLoginDays},
    set_login_day_var(StatusRole, NewLoginDay).

do_add_status(StatusList, MaxStatusDay, NewLoginDay, _Mod) when MaxStatusDay >= NewLoginDay ->
    StatusList;
do_add_status(StatusList, MaxStatusDay, NewLoginDay, Mod) ->
    NextStatusDay = MaxStatusDay + 1,
    case Mod:get(NextStatusDay) of
        #{} ->
            case lists:keyfind(NextStatusDay, 1, StatusList) of
                false ->
                    NewStatusList = [{NextStatusDay, ?login_days_status_act} | StatusList],
                    do_add_status(NewStatusList, NextStatusDay, NewLoginDay, Mod);
                Err ->
                    ?ERR("已有七天登录奖励记录:~w", [Err]),
                    do_add_status(StatusList, NextStatusDay, NewLoginDay, Mod)
            end;
        _ ->
            ?ERR("没有对应的七天登录奖励:~w", [NextStatusDay]),
            do_add_status(StatusList, NextStatusDay, NewLoginDay, Mod)
    end.
