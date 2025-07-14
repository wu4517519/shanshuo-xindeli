%%----------------------------------------------------
%% 活动登录推送页
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_role_push).
-export([
    push/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("login.hrl").

%% @doc 登录时推送
-spec push(#role{}) -> ok.
push(Role = #role{login = #login{prev_logout_time = LogoutTime}}) ->
    DayPushCount = var:get_var(Role, day, ?var_day_holiday_role_push_count, 0),
    MaxCount = holiday_role_push_data:get_const(count),
    OffTimePush = holiday_role_push_data:get_const(off_time_push),
    Time = date:unixtime(),
    case DayPushCount >= MaxCount orelse Time < (OffTimePush + LogoutTime) of
        true ->
            {ok, Role};
        _ ->
            AllIds = holiday_role_push_data:get_all(),
            L = [Id || {Id, StarTime, EndTime, Conds} <- AllIds, Time >= date:parse_time(StarTime) andalso Time =< date:parse_time(EndTime) andalso role_misc:check_open_cond(Conds, Role) == true],
            sys_conn:pack_send(10360, {L}),
            NRole = var:set_var(Role, day, ?var_day_holiday_role_push_count, DayPushCount + 1),
            {ok, NRole}
    end.