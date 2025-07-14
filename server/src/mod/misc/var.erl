%%----------------------------------------------------
%% 变量处理模块 天变量每天0点重置
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(var).
-behaviour(gen_server).
-export([
        init/0
        ,login/1
        ,logout/1
        ,get_var/3
        ,get_var/4
        ,acc_var/3
        ,add_var/4
        ,add_var/5
        ,dec_var/3
        ,dec_max_var/4
        ,set_var/4
        ,del_var/3
        ,get_list_val/4
        ,get_list_val/5
        ,acc_list_val/4
        ,add_list_val/5
        ,add_list_val/6
        ,set_list_val/5
        ,del_list_val/4
        ,calc_online_time/1
        ,reset/2
        ,reset_var/4
        ,reset_five_var/3
        ,day_online_time/1
        ,total_online_time/1
        ,check_cd/3
        ,zero_push/1
        ,five_push/1
        ,set_charge_count/2

        %% 获取支持不在线变量
        ,get_role_some_var/3
        ,get_role_var_cluster/4
        ,get_role_var/4
        ,update_role_var_list/3
        ,acc_role_var/4
        ,set_role_var/4

        %% 时间变量 频繁使用可考虑
        ,date/0
        ,date_var/1
    ]
).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("timer.hrl").
-include("assets.hrl").
-include("trigger.hrl").

%% 旧版本积天豪礼id, 用于var中处理角色超时数据时  这些id的数据不删 预防玩家很久登录后找不到数据
-define(old_holiday_accumulate_id, [{holiday, 1021}, {holiday, 11007}, {holiday, 13014}, {holiday, 15011}, {holiday, 17010}, {holiday, 19003}, {holiday, 21001}, {holiday, 23010}, {holiday, 27013},{holiday, 41015}]).

-define(role_zero_flush, [   %% 角色0点刷新调用 {zero_flush | all | login, MODULE, Fun, Args}
        {zero_flush, friend, zero_push, []}
        ,{all, exchange_gift, zero_flush, []}
        ,{all,  quest, five_flush, [type]}      %% 每日任务改为0点更新
        ,{all, activity, zero_flush, []}
        ,{zero_flush, charge, zero_flush, []}
        ,{login, holiday_role, zero_flush, []}   %% 0点时活动进程会负责全服0点更新
        ,{all, checkin, flush, []}
        ,{zero_flush, login_days, flush, []}
        ,{zero_flush, month_card, flush, []}
        ,{all, arena, zero_flush, []}
        ,{all, assets, zero_flush, [old_role]}
        ,{all, day_goals, zero_flush, []}
        ,{all, holiday_dial, zero_flush, []}
        ,{all, charge_misc, zero_flush, []}
        ,{all, endless, zero_flush, []}
%%        ,{all, expedition, zero_flush, []}
        ,{all, month_fund, zero_flush, []}
        ,{all, dungeon_stone, zero_flush, []}
        ,{all, adventure, zero_flush, []}
        ,{all, sky_ladder, zero_flush, []}
        ,{all, shipping, flush, []}
        ,{all, guild_quest, five_flush, [same_week]}
        ,{all, holiday_lanterm_adventure, zero_flush, []}
        ,{all, holiday_lanterm_adventure1, zero_flush, []}
        ,{all, holiday_lanterm_adventure2, zero_flush, []}
        ,{all, holiday_lanterm_adventure3, zero_flush, []}
        ,{all, arena_elite_lib, zero_flush, []}
        ,{zero_flush, day_goals_new, zero_flush, []}
        ,{all, element_temple, zero_flush, []}
        ,{all, holiday_dial2, zero_flush, []}
        ,{zero_flush, welfare, zero_flush, []}
        ,{all, dungeon_heaven_lib, zero_flush, []}
        ,{all, holiday_boss, zero_flush, []}
        ,{zero_flush, holiday_war_order, zero_flush, []}
        ,{all, holiday_holy_eqm, zero_flush, []}
        ,{all, week_card, zero_flush, []}
        ,{all, arena_cluster, zero_flush, []}
        ,{all, holiday_accumulate, zero_flush, []}
        ,{all, guild_dun_lib, five_flush, []}
        ,{all, holiday_boss_new, zero_flush, []}
        ,{zero_flush, holiday_return_sign, zero_flush, []}
        ,{all, holiday_return, zero_flush, []}
        ,{all, role_auth, login, []}
        ,{all, home_pet_lib, zero_flush, []}
        ,{all, home, zero_flush, []}
        ,{all, holiday_predict, zero_flush, []}
        ,{all, holiday_personal_gift, zero_flush, []}
        ,{all, resonate_extract, zero_flush, []}
        ,{all, sprite_hatch, zero_flush, []}
        ,{all, holiday_term_begins, zero_flush, []}
        ,{all, holiday_petard, zero_flush, []}
        ,{zero_flush, role_weekly, zero_flush, []}
        ,{all, arena_elite_war_order, zero_flush, []}
        ,{all, holiday_fire_gift, zero_flush, []}
        ,{all, holiday_return_new, zero_flush, []}
        ,{all, holiday_return_new_feat, zero_flush, []}
%%        ,{all, secret_dun, zero_flush, []}
        ,{all, holiday_charge_rebate, zero_flush, []}
        ,{all, holiday_charge_reset, zero_flush, []}
        ,{all, holiday_optional_lottery, zero_flush, []}
        ,{all, holiday_lucky_dog_lib, zero_flush, []}
        ,{all, holiday_time_award, zero_flush, []}
        ,{all, holiday_valentines, zero_flush, []}
        ,{all, planes, zero_flush, []}
        ,{all, planes_war_order, zero_flush, []}
        ,{zero_flush, holiday_new_war_order, zero_flush, []}
        ,{all, subscriber, zero_flush, []}
        ,{all, holiday_dime, zero_flush, []}
        ,{all, holiday_new_week_card, zero_flush, []}
        ,{all, holiday_practise_tower_lib, zero_flush_log, []}
        ,{all, red_point, zero_flush, []}
        %% 放最后
        ,{zero_flush, ?MODULE, zero_push, []}
    ]
).

-define(role_five_flush, [   %% 角色5点刷新调用 {five_flush | all | login, MODULE, Fun, Args}
        {all, dungeon, five_flush, []}
        ,{all, arena, five_flush, []}
        %% ,{all, boss, five_flush, []}
        ,{all, recruit, five_flush, []}

        %% ,{all, star_divination, five_flush, []}
        
        %% ,{all, escort, five_flush, []}

        %% 放最后
        ,{five_flush, ?MODULE, five_push, []}
    ]
).

-define(group_zero_exec, [ %% var管理进程执行 {Mod, Fun, Args}
    ]
).

-define(merge_ver_change_list, [ %% 合服版本变化处理 角色进程 {Mod, Fun, Args}
    {arena, merge_flush, []}
    ,{charge_misc, merge_flush, []}
    ,{arena_cluster, merge_flush, []}
]).

-define(var_online_time, 180). %% 在线时间定时结算时间间隔
-define(keyfind_val(Key, Vars, DefVal),
    case lists:keyfind(Key, 1, Vars) of
        {Key, Val} -> Val;
        _ -> DefVal
    end
).
-define(keyfind_timeout_val(Key, Vars, DefVal), 
    case lists:keyfind(Key, 1, Vars) of
        {_, {0, Val}} -> Val; %% 永久的
        {{holiday, 41015}, {T, Val}} -> Val; %% 特殊活动先不处理过期
        {_, {T, Val}} ->
            Now = date:unixtime(),
            case T > Now of
                true -> Val;
                _ -> DefVal
            end;
        _ -> DefVal
    end 
).
-define(get_var_with_check(Do),
    case get_var(Role, other, Key, DefVal) of
        {T, Val} ->
            case Do of
                true -> Val;
                _ -> DefVal
            end;
        _ ->
            DefVal
    end
).

-type var_type() :: day | five | acc | other | {day, 1..86399} | week_five | week | {week, 0..86400*7} | month | {month, 0..86400*30} | timeout | {timeout, pos_integer()}.

%% @doc 初始化
-spec init() -> #m_var{}.
init() ->
    Now = date:unixtime(),
    #m_var{
       ver = ?VAR_VER
        ,last_reset_time = Now
        ,last_reset_day = date_var(?var_date_date)
        ,last_reset_week = date_var(?var_date_week_number)
        ,week_five_time = Now
    }.

%% @doc 0点更新推送
-spec zero_push(#role{}) -> ok.
zero_push(#role{pid = RolePid}) ->
    role_trigger:async_fire(RolePid, [#evt_zero_push{}, #r_evt_role_register_days{}]),
    ok.

%% @doc 5点更新推送
-spec five_push(#role{}) -> ok.
five_push(#role{pid = RolePid}) ->
    role_trigger:async_fire(RolePid, #evt_cli_loaded{}),
    ok.

%% 返回今天日期
date() ->
    date_var(?var_date_date).

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    {ok, Role0 = #role{m_var = MVar = #m_var{day_login = DayLogin, acc_login_count = AccLogin}}} = reset(Role, login),
    Role1 = role_timer:set(#timer{id = day_var_online_timer, timeout = ?var_online_time * 1000, times = -1, m = ?MODULE, f = calc_online_time, a = []}, Role0),
    role:apply(async, self(), {?MODULE, reset, [login]}),
    merge_ver(Role1#role{m_var = MVar#m_var{day_login = DayLogin + 1, acc_login_count = AccLogin + 1}}).
merge_ver(Role) ->
    case sys_env:get(merge_index, 0) of  
        0 ->
            {ok, Role};
        MergeIdx ->
            case MergeIdx > get_var(Role, other, ?var_other_merge_ver, 0) of
                true ->
                    do_merge_ver(?merge_ver_change_list, set_var(Role, other, ?var_other_merge_ver, MergeIdx));
                _ ->
                    {ok, Role} 
            end 
    end.
do_merge_ver([], Role) ->
    {ok, Role};
do_merge_ver([{Mod, Fun, Args} | T], Role) ->
    case catch erlang:apply(Mod, Fun, [Role | Args]) of
        ok ->
            do_merge_ver(T, Role);
        {ok, NRole} ->
            do_merge_ver(T, NRole);
        _Err ->
            ?ERR("角色[~ts]处理合服变化时出错,~w:~w:~w err=~w", [Role#role.name, Mod, Fun, Args, _Err]),
            do_merge_ver(T, Role) 
    end.

%% @doc 下线时间累计
logout(Role = #role{is_online = IsOnline, m_var = MVar = #m_var{last_acc_time = LastT, acc_time = AccT, total_acc_time = TotalAcc}}) when LastT > 0 andalso IsOnline == ?true ->
    Now = date:unixtime(),
    AddT = lists:min([?var_online_time, Now - LastT]),
    NRole = Role#role{m_var = MVar#m_var{login_charge_count = 0, login_charge_num = 0, last_acc_time = 0, acc_time = AccT + AddT, total_acc_time = TotalAcc + AddT}},
    {ok, NRole};
logout(_Role) ->
    ok.

%% @doc 设置充值次数
-spec set_charge_count(#role{}, pos_integer()) -> #role{}.
set_charge_count(Role = #role{m_var = MVar = #m_var{login_charge_count = LoginChargeCount, login_charge_num = LoginChargeNum, acc_charge_count = AccChargeCount}}, VipExp) ->
    Role#role{m_var = MVar#m_var{login_charge_count = LoginChargeCount + 1, login_charge_num = LoginChargeNum + VipExp, acc_charge_count = AccChargeCount + 1}}.

%% @doc 获取当前变量值
-spec get_var(#role{}, Mod::var_type(), Key::term()) -> Val::term().
get_var(Role, Mod, Key) ->
    get_var(Role, Mod, Key, def_var(Key)).
%% @doc 获取当前变量值
-spec get_var(#role{}, Mod::var_type(), Key::term(), DefVal::term()) -> Val::term().
get_var(Role, {day, 0}, Key, DefVal) ->
    get_var(Role, day, Key, DefVal);
get_var(Role, {day, OffSet}, Key, DefVal) ->
    ?get_var_with_check(date:is_same_day(T - OffSet, date:unixtime() - OffSet));
get_var(Role, {week, 0}, Key, DefVal) ->
    get_var(Role, week, Key, DefVal);
get_var(Role, {week, OffSet}, Key, DefVal) ->
    ?get_var_with_check(date:is_same_week(T, date:unixtime(), OffSet));
get_var(Role, {month, 0}, Key, DefVal) ->
    get_var(Role, month, Key, DefVal);
get_var(Role, {month, OffSet}, Key, DefVal) ->
    ?get_var_with_check(date:is_same_month(T, erlang:localtime(), OffSet));
get_var(#role{m_var = #m_var{day_vars = Vars}}, day, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{five_vars = Vars}}, five, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{week_vars = Vars}}, week, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{week_five_vars = Vars}}, week_five, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{month_vars = Vars}}, month, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(Role, {timeout,_}, Key, DefVal) ->
    get_var(Role, timeout, Key, DefVal);
get_var(#role{m_var = #m_var{timeout_vars = Vars}}, timeout, Key, DefVal) ->
    ?keyfind_timeout_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{timeout_vars = Vars}}, timeout2, Key, DefVal) ->
    case lists:keyfind(Key, 1, Vars) of
        {_, {0, Val}} -> {0, Val}; %% 永久的
        {_, {T, Val}} ->
            Now = date:unixtime(),
            case T > Now of
                true -> {T, Val};
                _ -> DefVal
            end;
        _ -> DefVal
    end;
get_var(#role{m_var = #m_var{acc_vars = Vars}}, acc, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal);
get_var(#role{m_var = #m_var{other_vars = Vars}}, other, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal).

%% @doc 对指定类型值作累加处理
-spec acc_var(#role{}, Mod::var_type(), Key::term()) -> #role{}.
acc_var(Role, Mod, Key) ->
    add_var(Role, Mod, Key, 1).

%% @doc 对指定类型值增加指定值处理
-spec add_var(#role{}, Mod::var_type(), Key::term(), AddVal::non_neg_integer()) -> #role{}.
add_var(Role, Mod, Key, AddVal) ->
    add_var(Role, Mod, Key, AddVal, def_var(Key)).
add_var(Role, Mod, Key, AddVal, DefVal) ->
    Val = get_var(Role, Mod, Key, DefVal),
    set_var(Role, Mod, Key, Val + AddVal).

%% @doc 对指定类型值作累减处理
-spec dec_var(#role{}, Mod::var_type(), Key::term()) -> #role{}.
dec_var(Role, Mod, Key) ->
    Val = get_var(Role, Mod, Key),
    set_var(Role, Mod, Key, max(0, Val - 1)).

%% @doc 对指定类型减少指定数值 并保证结果大于0
-spec dec_max_var(#role{}, Mod::var_type(), Key::term(), Val::non_neg_integer()) -> {NewVal::non_neg_integer(), #role{}}.
dec_max_var(Role, _Mod, _Key, 0) ->
    {0, Role};
dec_max_var(Role, Mod, Key, Val) ->
    N = get_var(Role, Mod, Key),
    NewVal = min(N, Val),
    NRole = set_var(Role, Mod, Key, N - NewVal),
    {NewVal, NRole}.

%% @doc 重置变量值
-spec set_var(#role{}, Mod::var_type(), Key::term(), Val::term()) -> #role{}.
set_var(Role, {day, 0}, Key, Val) ->
    set_var(Role, day, Key, Val);
set_var(Role, {day, _}, Key, Val) ->
    set_var(Role, other, Key, {date:unixtime(), Val});
set_var(Role, {week, 0}, Key, Val) ->
    set_var(Role, week, Key, Val);
set_var(Role, {week, _}, Key, Val) ->
    set_var(Role, other, Key, {date:unixtime(), Val});
set_var(Role, {month, 0}, Key, Val) ->
    set_var(Role, month, Key, Val);
set_var(Role, {month, _}, Key, Val) ->
    set_var(Role, other, Key, {erlang:localtime(), Val});
set_var(Role = #role{m_var = MVar = #m_var{day_vars = Vars}}, day, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{day_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{five_vars = Vars}}, five, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{five_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{week_vars = Vars}}, week, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{week_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{week_five_vars = Vars}}, week_five, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{week_five_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{month_vars = Vars}}, month, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{month_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{timeout_vars = Vars}}, {timeout, T}, Key, Val) ->
    NewVars = [{Key, {T, Val}} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{timeout_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{acc_vars = Vars}}, acc, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{acc_vars = NewVars}};
set_var(Role = #role{m_var = MVar = #m_var{other_vars = Vars}}, other, Key, Val) ->
    NewVars = [{Key, Val} | lists:keydelete(Key, 1, Vars)],
    Role#role{m_var = MVar#m_var{other_vars = NewVars}}.

%% @doc 删除变量值
-spec del_var(#role{}, Mod::var_type(), Key::term()) -> #role{}.
del_var(Role, _Mod, []) -> Role;
del_var(Role, Mod, [Key | T]) ->
    NRole = del_var(Role, Mod, Key),
    del_var(NRole, Mod, T);
del_var(Role, {day, 0}, Key) ->
    del_var(Role, day, Key);
del_var(Role, {day, _}, Key) ->
    del_var(Role, other, Key);
del_var(Role, {week, 0}, Key) ->
    del_var(Role, week, Key);
del_var(Role, {week, _}, Key) ->
    del_var(Role, other, Key);
del_var(Role, {month, 0}, Key) ->
    del_var(Role, month, Key);
del_var(Role, {month, _}, Key) ->
    del_var(Role, other, Key);
del_var(Role, {timeout, _}, Key) ->
    del_var(Role, timeout, Key);
del_var(Role = #role{m_var = MVar = #m_var{day_vars = Vars}}, day, Key) ->
    Role#role{m_var = MVar#m_var{day_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{five_vars = Vars}}, five, Key) ->
    Role#role{m_var = MVar#m_var{five_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{week_vars = Vars}}, week, Key) ->
    Role#role{m_var = MVar#m_var{week_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{week_five_vars = Vars}}, week_five, Key) ->
    Role#role{m_var = MVar#m_var{week_five_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{month_vars = Vars}}, month, Key) ->
    Role#role{m_var = MVar#m_var{month_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{timeout_vars = Vars}}, timeout, Key) ->
    Role#role{m_var = MVar#m_var{timeout_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{acc_vars = Vars}}, acc, Key) ->
    Role#role{m_var = MVar#m_var{acc_vars = lists:keydelete(Key, 1, Vars)}};
del_var(Role = #role{m_var = MVar = #m_var{other_vars = Vars}}, other, Key) ->
    Role#role{m_var = MVar#m_var{other_vars = lists:keydelete(Key, 1, Vars)}}.

%% @doc 判断角色CD CD时间保存在变量中
-spec check_cd(#role{}, Key::any(), MsT::non_neg_integer()) -> {true, #role{}} | false.
check_cd(Role, Key, MsT) ->
    Now = date:unixtime(ms),
    T = get_var(Role, other, Key, 0),
    case Now - T >= MsT of
        true -> {true, set_var(Role, other, Key, Now)};
        _ -> false
    end.

%% @doc 获取指定变量值列表中的键值
-spec get_list_val(#role{}, Mod::var_type(), Key::term(), K::term()) -> Val::term().
get_list_val(Role, Mod, Key, K) ->
    get_list_val(Role, Mod, Key, K, 0).

%% @doc 获取指定变量值列表中的键值
-spec get_list_val(#role{}, Mod::var_type(), Key::term(), K::term(), DefVal::term()) -> Val::term().
get_list_val(Role, Mod, Key, K, DefVal) ->
    ValList = get_var(Role, Mod, Key, []),
    case lists:keyfind(K, 1, ValList) of
        {K, Val} -> Val;
        _ -> DefVal
    end.

%% @doc 累计指定变量列表中指定键值
-spec acc_list_val(#role{}, Mod::var_type(), Key::term(), K::term()) -> #role{}.
acc_list_val(Role, Mod, Key, K) ->
    add_list_val(Role, Mod, Key, K, 1).

%% @doc 给指定变量列表中指定键值增加指定值
-spec add_list_val(#role{}, Mod::var_type(), Key::term(), K::term(), AddV::non_neg_integer()) -> #role{}.
add_list_val(Role, Mod, Key, K, AddV) ->
    add_list_val(Role, Mod, Key, K, AddV, 0).
add_list_val(Role, Mod, Key, K, AddV, DefVal) ->
    Val = get_list_val(Role, Mod, Key, K, DefVal),
    set_list_val(Role, Mod, Key, K, Val + AddV).

%% @doc 设置指定变量值列表中的键值
-spec set_list_val(#role{}, Mod::var_type(), Key::term(), K::term(), Val::term()) -> #role{}.
set_list_val(Role, Mod, Key, K, Val) ->
    ValList = get_var(Role, Mod, Key, []),
    NewValList = lists:keystore(K, 1, ValList, {K, Val}),
    set_var(Role, Mod, Key, NewValList).

%% @doc 删除指定变量值列表中的键值
-spec del_list_val(#role{}, Mod::var_type(), Key::term(), K::term()) -> #role{}.
del_list_val(Role, Mod, Key, K) ->
    ValList = get_var(Role, Mod, Key, []),
    NewValList = lists:keydelete(K, 1, ValList),
    set_var(Role, Mod, Key, NewValList).

%% @doc 获取当天在线时长
-spec day_online_time(#role{}) -> T::non_neg_integer().
day_online_time(#role{m_var = #m_var{acc_time = AccT, last_acc_time = LastT}}) ->
    Now = date:unixtime(),
    AddT = lists:min([?var_online_time, Now - LastT]),
    AccT + AddT.

%% @doc 获取历史在线时长
-spec total_online_time(#role{}) -> T::non_neg_integer().
total_online_time(#role{m_var = #m_var{total_acc_time = AccT, last_acc_time = LastT}}) ->
    Now = date:unixtime(),
    AddT = lists:min([?var_online_time, Now - LastT]),
    AccT + AddT.

%%-----------------------------------------
%% 角色在线、不在线变量操作
%%-----------------------------------------

%% @doc 获取角色多个变量
-spec get_role_some_var(role_id(), Label::day | timeout | other, [{Key::term(), DefVal::term()}]) -> [Val::term()].
get_role_some_var(RoleId, Label, L) ->
    RoleVal = lookup_role_var(Label, RoleId),
    [get_role_var(RoleVal, Label, Key, DefVal) || {Key, DefVal} <- L].

%% @doc 跨服获取角色指定值
-spec get_role_var_cluster(role_id(), Label::day | timeout | other, Key::term(), DefVal::term()) -> Val::term().
get_role_var_cluster(RoleId = {_, SrvId}, Label, Key, DefVal) ->
    case catch cluster_lib:call(SrvId, ?MODULE, get_role_var, [RoleId, Label, Key, DefVal]) of
        Val when is_integer(Val) ->
            Val;
        _ ->
            DefVal
    end.

%% @doc 获取角色指定值
-spec get_role_var(role_id(), Label::day | timeout | other, Key::term(), DefVal::term()) -> Val::term().
get_role_var(RoleId = {_, _}, Label, Key, DefVal) ->
    get_role_var(lookup_role_var(Label, RoleId), Label, Key, DefVal);
get_role_var(R, Label, #{key := Key, k := K}, DefVal) ->
    L = get_role_var(R, Label, Key, []),
    list_util:keyfind(K, L, DefVal);
get_role_var(#role_var{vars = Vars}, timeout, Key, DefVal) ->
    ?keyfind_timeout_val(Key, Vars, DefVal);
get_role_var(#role_var{vars = Vars}, _Label, Key, DefVal) ->
    ?keyfind_val(Key, Vars, DefVal).

%% @doc 更新多个变量
-spec update_role_var_list(role_id(), Label::day | timeout | other, [Item]) -> [Val::term()] when
    Item :: {set, Key::term(), Val::term()}           %% 重新设置值
    | {del, Key::term()}                              %% 删除指定值
    | {func, Func::function()}
    | {min, Key::term(), Val::non_neg_integer()}      %% 保存小值
    | {max, Key::term(), Val::non_neg_integer()}      %% 保存大值
    | {acc, Key::term(), AddVal::non_neg_integer()}   %% 累加1
    | {acc, Key::term(), DefVal::non_neg_integer(), AddVal::non_neg_integer(), MaxVal::non_neg_integer()}   %% 累加1
    | {dec, Key::term(), DecVal::non_neg_integer(), DecVal::non_neg_integer(), MinVal::non_neg_integer()}.  %% 减少值，并确保不小于下限
update_role_var_list({_, <<>>}, _Label, _L) ->
    ok;
update_role_var_list(RoleId, Label, L) ->
    cast({update, RoleId, Label, L}).

%% @doc 更新变量
set_role_var(RoleId, Label, Key, Val) ->
    update_role_var_list(RoleId, Label, [{set, Key, Val}]).

%% @doc 累加处理
acc_role_var(RoleId = {_, _}, Label, Key, DefVal) ->
    update_role_var_list(RoleId, Label, [{acc, Key, DefVal, 1, 99999999999999}]).

%% @doc 获取时间变量
-spec date_var(Key::any()) -> any().
date_var(Key) ->
    case catch ets:lookup(date_var, Key) of
        [{Key, Val}] -> Val;
        _ -> date_def_var(Key)
    end.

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
    dets:open_file(role_other_var, [{file, "./dets/role_other_var.dets"}, {keypos, #role_var.id}]),
    ets:new(role_other_var, [set, named_table, public, {keypos, #role_var.id}]),
    dets:to_ets(role_other_var, role_other_var),
    dets:open_file(role_day_var, [{file, "./dets/role_day_var.dets"}, {keypos, #role_var.id}]),
    ets:new(role_day_var, [set, named_table, public, {keypos, #role_var.id}]),
    dets:to_ets(role_day_var, role_day_var),
    dets:open_file(role_timeout_var, [{file, "./dets/role_timeout_var.dets"}, {keypos, #role_var.id}]),
    ets:new(role_timeout_var, [set, named_table, public, {keypos, #role_var.id}]),
    dets:to_ets(role_timeout_var, role_timeout_var),
    ets:new(date_var, [set, named_table, public, {keypos, 1}]),
    ets:new(date_parse, [set, named_table, public, {keypos, 1}]),
    reset_date_var(erlang:date()),
    State = #state{},
    put(update_hour_zero, erlang:send_after(date:next_diff(0, 0, 0) * 1000, self(), update_hour_zero)),
    put(update_hour_five, erlang:send_after(date:next_diff(5, 0, 0) * 1000, self(), update_hour_five)),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 对指定值作累加处理
handle_cast({update, RoleId, Label, L = [_ | _]}, State) when Label =:= day orelse Label =:= other orelse Label =:= timeout ->
    R = #role_var{} = lookup_role_var(Label, RoleId),
    case reset_role_var(L, Label, R) of 
        NewR = #role_var{} ->
            save_role_var(Label, NewR);
        _Err ->
            ?ERR("更新角色变量时出错:~w", [_Err])
    end,
    {noreply, State};

handle_cast(date_reset, State) ->
    reset_date_var(erlang:date()),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 0点更新
handle_info(update_hour_zero, State) ->
    %% Date = erlang:date(),
    Now = date:unixtime(),
    {Date, _} = date:seconds_to_datetime(Now),
    reset_date_var(Date),
    ?INFO("zero_update==~w, now=~w", [Date, Now]),

    group_zero_exec(),
    ets:delete_all_objects(role_day_var),
    dets:delete_all_objects(role_day_var),
    role_group:apply(world, {?MODULE, reset_var, [Date, Now, zero_flush]}),
    catch erlang:cancel_timer(get(update_hour_zero)),
    put(update_hour_zero, erlang:send_after(date:next_diff(0, 0, 0) * 1000, self(), update_hour_zero)),
    {noreply, State};

%% 5点更新
handle_info(update_hour_five, State) ->
    Date = erlang:date(),
    reset_date_var(Date),
    catch erlang:cancel_timer(get(update_hour_five)),
    put(update_hour_five, erlang:send_after(date:next_diff(5, 0, 0) * 1000, self(), update_hour_five)),
    guild_dun_mgr:five_plush(),
    role_group:apply(world, {?MODULE, reset_five_var, [date_def_var(?var_date_five), five_flush]}),
    ets:delete_all_objects(date_parse),
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("接收到非法信息:~w", [_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:insert(role_day_var, ets:tab2list(role_day_var)),
    dets:insert(role_timeout_var, ets:tab2list(role_timeout_var)),
    dets:insert(role_other_var, ets:tab2list(role_other_var)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%----------------------------------
%% 内部方法
%%----------------------------------

%% @doc 更新ETS
save_role_var(Label, R) ->
    Tab = label_to_tab(Label),
    dets:insert(Tab, R),
    ets:insert(Tab, R).

%% 获取
lookup_role_var(Label, RoleId) ->
    Tab = label_to_tab(Label),
    case catch ets:lookup(Tab, RoleId) of
        [R = #role_var{}] -> R;
        _ -> #role_var{id = RoleId}
    end.

%% 类型表
label_to_tab(day) -> role_day_var;
label_to_tab(timeout) -> role_timeout_var;
label_to_tab(other) -> role_other_var.

%% 重置数值
reset_role_var([], _Label, R) ->
    R;
reset_role_var([I | T], Label, R) ->
    NewR = reset_role_var(I, Label, R),
    reset_role_var(T, Label, NewR);
reset_role_var({min, Key, Val}, Label, R) ->
    Val1 = get_role_var(R, Label, Key, Val),
    do_set_role_var(R, Label, Key, min(Val, Val1));
reset_role_var({max, Key, Val}, Label, R) ->
    Val1 = get_role_var(R, Label, Key, Val),
    do_set_role_var(R, Label, Key, max(Val, Val1));
reset_role_var({acc, Key, AddVal}, Label, R) ->
    Val = get_role_var(R, Label, Key, 0),
    do_set_role_var(R, Label, Key, Val + AddVal);
reset_role_var({acc, Key, DefVal, AddVal, MaxVal}, Label, R) ->
    Val = get_role_var(R, Label, Key, DefVal),
    do_set_role_var(R, Label, Key, min(MaxVal, Val + AddVal));
reset_role_var({dec, Key, DefVal, DecVal, MinVal}, Label, R) ->
    Val = get_role_var(R, Label, Key, DefVal),
    do_set_role_var(R, Label, Key, max(MinVal, Val - DecVal));
reset_role_var({set, Key, Val}, Label, R) ->
    do_set_role_var(R, Label, Key, Val);
reset_role_var({del, Key}, Label, R) ->
    del_role_var(R, Label, Key);
reset_role_var({func, Func}, _Label, R) ->
    Func(R);
reset_role_var(_, _Label, R) ->
    R.

%% @doc 设置值
do_set_role_var(R = #role_var{vars = Vars}, _Label, #{key := Key, k := K}, Val) ->
    L = ?keyfind_val(Key, Vars, []),
    L1 = lists:keystore(K, 1, L, {K, Val}),
    R#role_var{vars = [{Key, L1} | lists:keydelete(Key, 1, Vars)]};
do_set_role_var(R = #role_var{vars = Vars}, _Label, Key, Val) ->
    R#role_var{vars = [{Key, Val} | lists:keydelete(Key, 1, Vars)]}.

%% @doc 删除值
del_role_var(R = #role_var{vars = Vars}, _Label, #{key := Key, k := K}) ->
    L = ?keyfind_val(Key, Vars, []),
    L1 = lists:keydelete(K, 1, L),
    R#role_var{vars = [{Key, L1} | lists:keydelete(Key, 1, Vars)]};
del_role_var(R = #role_var{vars = Vars}, _Label, Key) ->
    R#role_var{vars = lists:keydelete(Key, 1, Vars)}.

%% @时间初始化
reset_date_var(Date) ->
    ets:insert(date_var, {?var_date_date, Date}),
    ets:insert(date_var, {?var_date_week_day, date:day_of_the_week(Date)}),
    ets:insert(date_var, {?var_date_week_number, calendar:iso_week_number(Date)}),
    ets:insert(date_var, {?var_date_zero, date_def_var(?var_date_zero)}),
    ets:insert(date_var, {?var_date_five, date_def_var(?var_date_five)}),
    ets:insert(date_var, {?var_date_month_start, date_def_var(?var_date_month_start)}),
    ets:insert(date_var, {?var_date_next_month_start, date_def_var(?var_date_next_month_start)}).

%% 重置变量 0点或角色登录情况
reset(Role = #role{m_var = MVar = #m_var{last_reset_day = {LastY, LastM, LastD}, last_reset_five = ResetFive}}, Push) ->
    Now = date:unixtime(),
    {ok, Role1} = case date_var(?var_date_date) of
        {LastY, LastM, LastD} ->
            {ok, Role#role{m_var = MVar#m_var{last_acc_time = Now}}};
        {Y, M, D} ->
            reset_var(Role#role{m_var = MVar}, {Y, M, D}, Now, Push)
    end,
    {ok, Role2} =
    case date_var(?var_date_five) of
        ResetFive -> {ok, Role1};
        NextFiveTime -> reset_five_var(Role1, NextFiveTime, Push)
    end,
    reset_timeout_var(Role2, Now).
reset_var(Role = #role{m_var = MVar = #m_var{last_reset_time = LastT, last_reset_day = {LastY, LastM, _LastD}, last_reset_week = LastWeek, acc_days = AccDays, month_days = MonthDays, best_days = BestDays, now_days = NowDays}}, {Y, M, D}, Now, Push) ->
    {SameMonth, MVar1} = case Y =:= LastY andalso M =:= LastM of
        true -> {?true, MVar#m_var{month_days = MonthDays + 1}};
        _ -> {?false, MVar#m_var{month_vars = [], month_days = 1}}
    end,
    {SameWeek, MVar2} = case date_var(?var_date_week_number) of
        LastWeek -> {true, MVar1};
        NewWeek -> {false, MVar1#m_var{week_vars = [], last_reset_week = NewWeek}}
    end,
    Days = case LastT of
        0 -> 1;
        _ -> max(1, date:day_diff(LastT + 1, Now))
    end,
    NewNowDays = case Days of
        1 -> NowDays + 1;
        _ -> 1
    end,
    NewBestDays = max(BestDays, NewNowDays),
    Role0 = Role#role{m_var = MVar2#m_var{day_vars = [], day_login = 0, acc_time = 0, last_reset_time = Now, last_acc_time = Now, last_reset_day = {Y, M, D}, acc_days = AccDays + 1, best_days = NewBestDays, now_days = NewNowDays}},
    NRole = zero_flush(?role_zero_flush, Role0, Push, Role, Now, Days, SameWeek, SameMonth),
    case Push of 
        zero_flush ->
            log:save(logout, {NRole}),
            put(login_idx, util:get(login_idx,1)+1),
            log:save(login, {NRole});
        _ -> skip 
    end,
    {ok, NRole}.
reset_five_var(Role = #role{id = {_, _SrvId}, m_var = MVar = #m_var{last_reset_five = LastTime, week_five_time = WeekFiveTime}, channel = _Channel}, NextFiveTime, Push) ->
    Now = date:unixtime(),
    Days = case LastTime of
        0 -> 1;
        _ -> max(1, (NextFiveTime - LastTime) div 86400)
    end,
    SameWeek = date:is_same_week(Now, WeekFiveTime, 18000),
    Role0 = case SameWeek of 
                false ->
                    Role#role{m_var = MVar#m_var{five_vars = [], last_reset_five = NextFiveTime, week_five_vars = [], week_five_time = Now}};
                _ ->
                    Role#role{m_var = MVar#m_var{five_vars = [], last_reset_five = NextFiveTime}}
            end,
    NRole = zero_flush(?role_five_flush, Role0, Push, Role, date:unixtime(), Days, SameWeek, true),
    {ok, NRole}.

%% 计算角色当天在线时间 %% @todo 断线状态不处理累计时间，预防统计的时间比玩家记录的时间偏差过大
calc_online_time(Role = #role{is_online = IsOnline, m_var = MVar = #m_var{last_acc_time = LastT, acc_time = AccT, total_acc_time = TotalAcc}}) when IsOnline == ?true ->
    Now = date:unixtime(),
    AddT = min(?var_online_time, Now - LastT),
    Nr = Role#role{m_var = MVar#m_var{last_acc_time = Now, acc_time = AccT + AddT, total_acc_time = TotalAcc + AddT}},
    ?DEBUG("累计在线时间:~w", [IsOnline]),
    %% 相关事件产生
    {ok, Nr};
calc_online_time(Role) ->
    {ok, Role}.

%% @doc 重置超时变量
reset_timeout_var(Role, Now) ->
    HRole = #role{m_var = MVar = #m_var{timeout_vars = TimeoutVars}} = holiday_lib:reset_tv_timeout(Role, Now),
    NewTimeoutVars = [{Key, {T, Val}} || {Key, {T, Val}} <- TimeoutVars, ((T > Now orelse T =:= 0) orelse lists:member(Key, ?old_holiday_accumulate_id))], %% 删除已过期变量
    DelTimeoutVars = [{{delay_del, Key}, {Now + ?day_s(5), Val}} || {Key, {T, Val}} <- TimeoutVars, T > 0, Now >= T, not is_delay_del(Key)], %% 延时删除已过期变量 预防出问题时有补救方法
    NewMVar = MVar#m_var{timeout_vars = NewTimeoutVars ++ DelTimeoutVars},
    NewRole = HRole#role{m_var = NewMVar},
    {ok, NewRole}.
is_delay_del({delay_del, _}) -> true;
is_delay_del(_) -> false.

%% @doc 0点更新处理
zero_flush([], Role, _Push, _OldRole, _Now, _Days, _SameWeek, _SameMonth) ->
    Role;
zero_flush([{DoType, Mod, Fun, Args0} | T], Role = #role{name = Name}, Push, OldRole, Now, Days, SameWeek, SameMonth) when DoType =:= all orelse DoType =:= Push ->
    ArgFun =
    fun(type) -> Push;
       (old_role) -> OldRole;
       (days) -> Days;
       (same_week) -> SameWeek;
       (same_month) -> SameMonth;
       (now) -> Now;
       (A) -> A
    end,
    Args = [ArgFun(A) || A <- Args0],
    NewArgs = case {Mod, Fun} of
        _ -> [Role | Args]
    end,
    case catch erlang:apply(Mod, Fun, NewArgs) of
        ok ->
            zero_flush(T, Role, Push, OldRole, Now, Days, SameWeek, SameMonth);
        {ok, NRole} when is_record(NRole, role) ->
            zero_flush(T, NRole, Push, OldRole, Now, Days, SameWeek, SameMonth);
        NRole = #role{} ->
            zero_flush(T, NRole, Push, OldRole, Now, Days, SameWeek, SameMonth);
        _Err ->
            server_monitor:error(?error_zero_update),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("0点更新处理失败"), util:fbin(?LS("角色[~w:~ts]0点更新处理失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            ?ERR("角色[~ts]执行0点刷新调用[~w:~w:~w]时发生异常：~w", [Name, Mod, Fun, Args, _Err]),
            zero_flush(T, Role, Push, OldRole, Now, Days, SameWeek, SameMonth)
    end;
zero_flush([_ | T], Role, Push, OldRole, Now, Days, SameWeek, SameMonth) ->
    zero_flush(T, Role, Push, OldRole, Now, Days, SameWeek, SameMonth).


group_zero_exec() ->
    [catch erlang:apply(M, F, A) || {M, F, A} <- ?group_zero_exec].

%% 天变量默认值
%% def_var(?var_casino_free_num) -> 1;
def_var(_Key) -> 0.

date_def_var(?var_date_date) -> erlang:date();
date_def_var(?var_date_five) -> date:unixtime({next_time,{5,0,0}});
date_def_var(?var_date_zero) ->
    {M, S, MS} = date:now(),
    {_, Time} = calendar:now_to_local_time({M, S, MS}),
    M * 1000000 + S - calendar:time_to_seconds(Time);
date_def_var(?var_date_week_day) -> date:day_of_the_week(erlang:date());
date_def_var(?var_date_week_number) -> calendar:iso_week_number(erlang:date());
date_def_var(?var_date_month_start) ->
    {{_Y,_M,D},{H,M,S}} = calendar:local_time(),
    date:unixtime() - ?day_s(D-1) - ?hour_s(H) - ?minu_s(M) - S;
date_def_var(?var_date_next_month_start) ->
    {Y,M,_D} = erlang:date(),
    case M >= 12 of
        true -> date:datetime_to_seconds({{Y+1,1,1},{0,0,0}});
        _ -> date:datetime_to_seconds({{Y,M+1,1},{0,0,0}})
    end.
