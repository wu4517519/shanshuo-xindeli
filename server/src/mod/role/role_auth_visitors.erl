%%----------------------------------------------------
%% 游客模式
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_auth_visitors).
-export([
    set_visitors_time/1
    ,apply_visitors_time/2
    ,apply_reset_time/1
    ,apply_out_time/1
    ,login_out/1
    ,check_arge/2
    ,is_visitors/1
]).
-include("common.hrl").
-include("role.hrl").
-include("login.hrl").
-include("timer.hrl").
-include("var.hrl").

-define(role_auth_visitors_end_time, 3600).

%% @doc 设置游客模式数据
check_arge(Role = #role{platform = Platform}, 0) when Platform == <<"symlf">> ->
    Role1 = var:set_var(Role, other, ?var_other_role_auth_visitors, ?true),
    {ok, NewRole} = set_visitors_time(Role1),
    NewRole;
check_arge(Role, _) ->
    case var:get_var(Role, other, ?var_other_role_auth_visitors, ?false) of
        ?true -> %% 原本是游客 现在设置为非游客模式 （todo 大世界服先不去除数据，留着查看吧，预计数据量不大, 后续可根据数据量处理lfl.2020.1.07）
            Role1 = var:set_var(Role, other, ?var_other_role_auth_visitors, ?false),
            Role1;
        _ ->
            Role
    end.

%% @doc 设置游客模式定时器
set_visitors_time(Role = #role{account = Account, platform = Platform}) when Platform == <<"symlf">> ->
    case is_visitors(Role) of
        true ->
            case get(role_auth_visitors_old_time) of
                {ResetTime, OldTime} ->
                    apply_visitors_time(Role, {ResetTime, OldTime});
                _ ->
                    catch big_world_lib:cast(center_all, c_role_auth_visitors, info, [{update_time, Account, self()}]),
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
set_visitors_time(Role) ->
    {ok, Role}.

%% @doc 设置游客模式定时器回调
apply_visitors_time(Role, {ResetTime, OldTime}) ->
    Now = date:unixtime(),
    ResetEndTime = max(1, ResetTime - Now),
    LoginTime = calc_this_time(Role),
    OutTime = max(1, ?role_auth_visitors_end_time - (LoginTime + OldTime)),
    Timer1 = #timer{id = role_auth_visitors_reset_time, timeout = ResetEndTime * 1000, times = 1, m = ?MODULE, f = apply_reset_time, a = []},
    Role1 = role_timer:add(Timer1, Role),
    Timer2 = #timer{id = role_auth_visitors_out_time, timeout = OutTime * 1000, times = 1, m = ?MODULE, f = apply_out_time, a = []},
    Role2 = role_timer:add(Timer2, Role1),
    put(role_auth_visitors_old_time, {ResetTime, OldTime}),
    {ok, Role2}.

%% @doc 重置时间到了
apply_reset_time(Role = #role{account = Account}) ->
    catch big_world_lib:cast(center_all, c_role_auth_visitors, info, [{reset_time, Account, self()}]), %% 发送消息给大世界服重置累计时间
    {ok, Role}.

%% @doc 踢下线时间到了
apply_out_time(Role = #role{account = Account}) ->
    case is_visitors(Role) of
        true ->
            Val = var:get_var(Role, other, ?var_other_role_auth_visitors, ?false),
            case get(role_auth_visitors_old_time) of
                {_, AllLoginTime} when Val == ?true ->
                    LoginTime = calc_this_time(Role),
                    case (LoginTime + AllLoginTime) >= ?role_auth_visitors_end_time of
                        true ->
                            ?INFO("~ts游客模式时间已超时,账号累计时长:~w, 本次角色登录时长:~w", [Role#role.name, AllLoginTime, LoginTime]),
                            catch big_world_lib:cast(center_all, c_role_auth_visitors, info, [{time_out, Account}]),
                            sys_conn:pack_send(10394, {}),
                            {ok, Role};
                        _ ->
                            OutTime = max(1, ?role_auth_visitors_end_time - (LoginTime + AllLoginTime)),
                            Timer2 = #timer{id = role_auth_visitors_out_time, timeout = OutTime * 1000, times = 1, m = ?MODULE, f = apply_out_time, a = []},
                            Role2 = role_timer:add(Timer2, Role),
                            {ok, Role2}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 登出操作
login_out(Role = #role{account = Account}) ->
    case is_visitors(Role) of
        true ->
            AccTime0 = calc_this_time(Role),
            AddTime = util:if_true(AccTime0 > 300, AccTime0 - 300, AccTime0),
            catch big_world_lib:cast(center_all, c_role_auth_visitors, info, [{add_login_time, Account, AddTime}]);
        _ ->
            skip
    end,
    {ok, Role}.

%% 计算本次登录总时长
calc_this_time(#role{login = #login{login_time = LoginTime}}) ->
    Now = date:unixtime(),
    Now - LoginTime.

%% 是否游客模式
is_visitors(Role = #role{account = Account}) ->
    case ip_mgr:is_white_acc(Account) of
        Flag when Flag == true orelse Flag == false ->
            case var:get_var(Role, other, ?var_other_role_auth_visitors, ?false) of
                ?true ->
                    true;
                _ ->
                    false
            end;
        _ ->
            false
    end.


