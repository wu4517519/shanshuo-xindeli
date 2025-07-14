%%----------------------------------------------------
%% 回归活动签到
%%
%% @author wjh<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_return_sign).
-export([
    login/1
    ,info/1
    ,reward/2
    ,finish_reward/1
    ,zero_flush/1
    ,init/0
    ,is_all_gain/1
    ,is_all_gain/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_return.hrl").
-include("var.hrl").
-include("gain.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_return_sign{}.
init() -> #m_holiday_return_sign{}.

%% @doc 登录
-spec login(#role{}) -> #role{}.
login(Role = #role{m_holiday_return_sign = #m_holiday_return_sign{login_day = LoginDay}}) ->
    case holiday_return:check_open(Role) of
        {ok, _} ->
            MaxDay = holiday_return_data:max_day(),
            case LoginDay >= MaxDay of
                true ->
                    case is_all_gain(Role) of
                        true ->
                            Role;
                        false ->
                            add_status(Role,MaxDay)
                    end;
                false ->
                    {NewLoginDay, NRole} = new_login_day(Role, LoginDay),
                    add_status(NRole,NewLoginDay)
            end;
        _ ->
            Role
    end.
    
new_login_day(Role, LoginDay) ->
    case var:get_var(Role, day, ?var_day_hd_return_sign_login, 0) of
        0 ->
            NRole = var:set_var(Role, day, ?var_day_hd_return_sign_login, 1),
            {LoginDay + 1, NRole};
        _ ->
            {LoginDay, Role}
    end.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{m_holiday_return_sign = #m_holiday_return_sign{login_day = LoginDay}}) ->
    case holiday_return:check_open(Role) of
        {ok, _} ->
            MaxDay = holiday_return_data:max_day(),
            case LoginDay >= MaxDay of
                false ->
                    {NewLoginDay, NRole} = new_login_day(Role, LoginDay),
                    NewRole = add_status(NRole, NewLoginDay),
                    push_status(NewRole),
                    NewRole;
                true ->
                    Role
            end;
        _ ->
            Role
    end.

%% @doc 信息
-spec info(#role{}) -> [{Day :: integer(), Status :: integer()}].
info(#role{m_holiday_return_sign = #m_holiday_return_sign{status_list = StatusList}}) ->
    StatusList.

%% @doc 领取奖励
-spec reward(#role{}, Day :: integer()) -> {ok, binary(), #role{}} | {false, binary()}.
reward(Role = #role{m_holiday_return_sign = #m_holiday_return_sign{status_list = StatusList}}, Day) ->
    case holiday_return:check_open(Role) of
        {ok, _} ->
            case holiday_return_data:get(Day) of
                #{rewards := Rewards} ->
                    case lists:keyfind(Day, 1, StatusList) of
                        {Day, ?holiday_return_sign_status_act} ->
                            Gains = format:val_to_gain(Rewards, holiday_return_sign),
                            case role_gain:do_notice(Role, Gains) of
                                {ok, GainRole} ->
                                    NewStatusList = lists:keystore(Day, 1, StatusList, {Day, ?holiday_return_sign_status_gain}),
                                    NewRole = set_status_list(GainRole, NewStatusList),
                                    log:log_gain(Gains, Role, NewRole, ?T("回归活动_回归签到"), util:fbin("领取回归签到奖励:~w", [Day])),
                                    {ok, <<>>, NewRole};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("无法获取奖励")}
                            end;
                        {Day, ?holiday_return_sign_status_gain} ->
                            {false, ?T("您已领取过此天数的奖励")};
                        _ ->
                            {false, ?T("未达到领取奖励的相应登录天数")}
                    end;
                _ ->
                    {false, ?T("没有可以领取的天数奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 活动结束自动发放奖励
-spec finish_reward(#role{}) -> #role{}.
finish_reward(Role = #role{m_holiday_return_sign = MSign = #m_holiday_return_sign{status_list = StatusList}}) ->
    case holiday_return:check_open(Role) of
        {ok, _} ->
            Role;
        _ ->
            case is_all_gain(Role) of
                true ->
                    Role;
                false ->
                    {Rewards, NewStatusList} = get_all_gain(StatusList),
                    NRole = Role#role{m_holiday_return_sign = MSign#m_holiday_return_sign{status_list = NewStatusList}},
                    {Assets, Items} = format:split_assets_items(Rewards),
                    {ok, NewRole} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), ["回归签到"]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, ?T("回归签到")}]), Assets, Items, ?T("回归签到奖励自动发放"), ?day_s + date:unixtime()}),
                    NewRole
            end
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 计算所有未领取奖励
get_all_gain(StatusList) ->
    List = holiday_return_data:days(),
    get_all_gain(List, StatusList, []).

get_all_gain([], StatusList, Rewards) -> {Rewards, StatusList};
get_all_gain([Day | Rest], StatusList, Rewards) ->
    case lists:keyfind(Day, 1, StatusList) of
        {Day, ?holiday_return_sign_status_act} ->
            case holiday_return_data:get(Day) of
                #{rewards := Reward} ->
                    NewRewards = Reward ++ Rewards,
                    NewStatusList = lists:keyreplace(Day, 1, StatusList, {Day, ?holiday_return_sign_status_gain}),
                    get_all_gain(Rest, NewStatusList, NewRewards);
                _ ->
                    get_all_gain(Rest, StatusList, Rewards)
            end;
        _ ->
            get_all_gain(Rest, StatusList, Rewards)
    end.

%% @doc 推送状态列表
push_status(Role = #role{m_holiday_return_sign = #m_holiday_return_sign{status_list = StatusList}}) ->
    role:pack_send(Role, 25915, {StatusList}),
    ok.

%% @doc 设置状态列表
set_status_list(Role = #role{m_holiday_return_sign = MLoginDays}, NStatusList) ->
    NewMLoginDays = MLoginDays#m_holiday_return_sign{status_list = NStatusList},
    Role#role{m_holiday_return_sign = NewMLoginDays}.

%% @doc 是否所有奖励已领取
is_all_gain(#role{m_holiday_return_sign = #m_holiday_return_sign{status_list = StatusList}}) ->
    List = holiday_return_data:days(),
    is_all_gain(List, StatusList).

is_all_gain(_List, []) -> true;
is_all_gain([], _StatusList) -> true;
is_all_gain([Day | Rest], StatusList) ->
    case lists:keyfind(Day, 1, StatusList) of
        {Day, ?holiday_return_sign_status_act} ->
            false;
        _ ->
            is_all_gain(Rest, StatusList)
    end.

%% @doc 增加回归签到可领取状态
add_status(Role = #role{m_holiday_return_sign = MLoginDays = #m_holiday_return_sign{status_list = StatusList}}, NewLoginDay) ->
    MaxStatusDay =
        case lists:reverse(lists:keysort(1, StatusList)) of
            [{MaxDay, _} | _] ->
                MaxDay;
            _ -> 0
        end,
    NewStatusList = do_add_status(StatusList, MaxStatusDay, NewLoginDay, Role#role.name),
    NewMLoginDays = MLoginDays#m_holiday_return_sign{status_list = NewStatusList, login_day = NewLoginDay},
    Role#role{m_holiday_return_sign = NewMLoginDays}.

do_add_status(StatusList, MaxStatusDay, NewLoginDay, _RoleName) when MaxStatusDay >= NewLoginDay ->
    StatusList;
do_add_status(StatusList, MaxStatusDay, NewLoginDay, RoleName) ->
    NextStatusDay = MaxStatusDay + 1,
    case holiday_return_data:get(NextStatusDay) of
        #{} ->
            case lists:keyfind(NextStatusDay, 1, StatusList) of
                false ->
                    NewStatusList = [{NextStatusDay, ?holiday_return_sign_status_act} | StatusList],
                    do_add_status(NewStatusList, NextStatusDay, NewLoginDay, RoleName);
                Err ->
                    ?ERR("~ts已有回归签到奖励记录:~w", [RoleName, Err]),
                    do_add_status(StatusList, NextStatusDay, NewLoginDay, RoleName)
            end;
        _ ->
            ?ERR("~ts没有对应的回归签到奖励:~w", [RoleName, NextStatusDay]),
            do_add_status(StatusList, NextStatusDay, NewLoginDay, RoleName)
    end.



