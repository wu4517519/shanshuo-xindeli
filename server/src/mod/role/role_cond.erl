%%----------------------------------------------------
%% 条件检查接口
%% * 所有模块尽可能将角色相关的条件判定都在此实现，不要私自实现
%% * 判定的性能需要有保证，太耗性能且无法优化的判定请考虑去掉有绝对的必要
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(role_cond).
-export([
        check/2
    ]
).
-include("common.hrl").
-include("condition.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("attr.hrl").
-include("var.hrl").
-include("item.hrl").
-include("guild.hrl").
-include("holiday.hrl").
-include("role_misc.hrl").
-include("charge.hrl").
-include("dungeon.hrl").

%% @doc 执行列表中的所有判定
%% <div>当所有判定均为true时返回true，否则返回引起失败的判定条件</div>
%% <div>CondList: 条件列表</div>
%% <div>CondFalse: 判定失败的条件</div>
%% <div>关于返回的消息，如果条件中未带有自定义消息，则会使用相应的默认消息</div>
-spec check(CondList, #role{}) -> true | {false, CondFalse} when
    CondList :: [#condition{}],
    CondFalse :: #condition{}.
check([], _Role) -> true;
check([C | T], Role) ->
    case check(C, Role) of
        true -> check(T, Role);
        {false, Cond} -> {false, Cond}
    end;
check({Label, Op, Val, Msg}, Role) ->
    check(#condition{label = Label, op = Op, val = Val, msg = Msg}, Role);

%% 检查rpc请求cd是否满足条件
check(Cond = #condition{label = rpc_cooldown, val = Val}, _) ->
    Cooldown = {rpc_cooldown, get(rpc_code)},
    T = date:unixtime(),
    case get(Cooldown) of
        undefined ->
            put(Cooldown, T),
            true;
        T0 ->
            put(Cooldown, T),
            rtn(Cond, T - T0 < Val, ?T("发送请求太快"))
    end;

%% 必须处在正常状态
check(Cond = #condition{label = role_in_normal}, #role{status = Status}) ->
    rtn(Cond, Status =:= ?status_normal, ?T("当前状态下无法进行此操作"));

%% 必须处在死亡状态
check(Cond = #condition{label = role_is_die}, #role{status = Status}) ->
    rtn(Cond, Status =:= ?status_die, ?T("非死亡状态下无法进行此操作"));

%% 必须处在战斗状态
check(Cond = #condition{label = role_in_combat}, #role{status = Status}) ->
    rtn(Cond, Status =:= ?status_combat, ?T("非战斗状态下无法进行此操作"));

%% 必须处在非参加活动状态
check(Cond = #condition{label = event_normal}, #role{s_event = Event}) ->
    rtn(Cond, Event =:= ?event_normal, ?T("在参加活动时无法进行此操作"));

%% 必须处在指定活动状态
check(Cond = #condition{label = event, op = Op, val = Val}, #role{s_event = Event}) ->
    rtn(Cond, comp(Op, Event, Val), ?T("当前不在指定的活动状态无法进行此操作"));

%% 角色等级判定
check(Cond = #condition{label = lev, op = Op, val = Val}, #role{lev = Lev}) ->
    rtn(Cond, comp(Op, Lev, Val), msg(?T("您的等级不符合要求"), Op, Val));

%% 铜钱数量检查
check(Cond = #condition{label = coin, op = ge, val = Val}, #role{assets = #assets{coin = Coin}}) when Coin < Val ->
    %% @todo 发送铜钱购买弹窗
    rtn(Cond, false, ?T("您的铜钱不足"));
check(Cond = #condition{label = coin, op = Op, val = Val}, #role{assets = #assets{coin = Coin}}) ->
    rtn(Cond, comp(Op, Coin, Val), msg(?T("您的铜钱数量不符合要求"), Op, Val));

%% 元宝数量检查
check(Cond = #condition{label = gold, op = ge, val = Val}, #role{assets = #assets{gold = Gold}}) when Gold < Val ->
    %% @todo 发送充值弹窗
    rtn(Cond, false, ?T("您的钻石不足"));
check(Cond = #condition{label = gold, op = Op, val = Val}, #role{assets = #assets{gold = Gold}}) ->
    rtn(Cond, comp(Op, Gold, Val), msg(?T("您的钻石数量不符合要求"), Op, Val));

%% 性别检查
check(Cond = #condition{label = sex, val = ?sex_unknown}, #role{}) ->
    rtn(Cond, true, <<>>);
check(Cond = #condition{label = sex, op = eq, val = Val}, #role{sex = Sex}) ->
    rtn(Cond, Sex =:= Val, ?T("您的性别不符合要求"));

%% 职业检查
check(Cond = #condition{label = career, val = ?career_normal}, #role{}) ->
    rtn(Cond, true, <<>>);
check(Cond = #condition{label = career, op = eq, val = Val}, #role{career = Classes}) ->
    rtn(Cond, Classes =:= Val, ?T("您的职业不符合要求"));

%% 战力检查
check(Cond = #condition{label = power, op = Op, val = Val}, #role{power = Fc}) ->
    rtn(Cond, comp(Op, Fc, Val), msg(?T("您的战力不符合要求"), Op, Val));

%% VIP检查
check(Cond = #condition{label = vip, op = Op, val = Val}, Role = #role{}) ->
    Fc = vip:lev(Role),
    rtn(Cond, comp(Op, Fc, Val), msg(?T("您的VIP不符合要求"), Op, Val));

%% 通关剧情副本
check(Cond = #condition{label = dungeon_pass, val = DunId}, Role) ->
    IsPass = dungeon:is_pass(Role, DunId),
    DunName = case dungeon_data:get(DunId) of
                  #dungeon_data{name = Name} -> Name;
                  _ -> <<>>
              end,
    rtn(Cond, IsPass, util:fbin(?T("您未通关剧情副本~ts"), [DunName]));

%% 开服时间判断
check(Cond = #condition{label = open_srv_time, op = Op, val = Val}, _Role) ->
    Time = sys_env:get(open_timestamp),
    rtn(Cond, comp(Op, Time, Val), ?T("开服时间不对"));

%% 开服时间判断
check(Cond = #condition{label = open_srv_day, op = Op, val = Val}, _Role) ->
    Time = date:open_srv_day(),
    rtn(Cond, comp(Op, Time, Val), ?T("开服天数不对"));

%% 天时间判断
check(Cond = #condition{label = day_time, op = not_in, val = [Min, Max]}, _Role) ->
    T = date:unixtime() - date:unixtime(zero),
    rtn(Cond, T < Min orelse T > Max, ?T("时间不对"));
check(Cond = #condition{label = day_time, op = include, val = [Min, Max]}, _Role) ->
    T = date:unixtime() - date:unixtime(zero),
    rtn(Cond, T >= Min andalso T =< Max, ?T("时间不对"));

%% 注册天数检查
check(Cond = #condition{label = reg_day, op = Op, val = Val}, Role) ->
    EndTime = holiday_role:parse_time({reg_day, Val}, Role),
    rtn(Cond, comp(Op, date:unixtime(), EndTime), msg(?T("您的注册天数不符合要求"), Op, Val));

%% 持续天数的注册时间检查
check(Cond = #condition{label = reg_last_day, op = Op, val = {CampId, RegDay}}, Role) ->
    case var:get_var(Role, timeout, {holiday_first_time, CampId}, undefined) of
        Time when is_integer(Time) ->
            true;
        _ ->
            EndTime = holiday_role:parse_time({reg_day, RegDay}, Role),
            rtn(Cond, comp(Op, date:unixtime(), EndTime), msg(?T("您的注册天数不符合要求"), Op, RegDay))
    end;

%% 是否充值过
check(Cond = #condition{label = is_charge, op = Op, val = Val}, Role) ->
    Bool = charge_misc:is_charge(Role),
    rtn(Cond, comp(Op, Bool, Val), msg(?T("充值条件不符和要求"), Op, Val));

%% 已参加指定活动（特殊处理）
check(Cond = #condition{label = holiday_join, op = eq, val = {CampId, _Bid}}, Role) ->
    Bool = case holiday_lib:get_tv_val(CampId, Role) of
               undefined -> false;
               _ -> true
           end,
    rtn(Cond, Bool, ?T("未参加活动"));

%% 未参加指定活动（特殊处理）
check(Cond = #condition{label = holiday_join, op = ue, val = {CampId, _Bid}}, Role) ->
    Bool = case holiday_lib:get_tv_val(CampId, Role) of
               undefined -> true;
               _ -> false
           end,
    rtn(Cond, Bool, ?T("已参加活动"));

check(Cond = #condition{label = join_rebirth, op = Op, val = Val}, #role{id = Rid, platform = Platform}) ->
    case Platform == <<"dev">> orelse Platform == <<"release2">> of
        true ->
            true;
        _ ->
            IsRebirth = holiday_rebirth_data:get_rid(Rid),
            rtn(Cond, comp(Op, IsRebirth, Val), ?T("您的条件不符合要求"))
    end;

%% 合服时间判断
check(Cond = #condition{label = merge_srv_day, op = Op, val = Val}, _Role) ->
    Time = game_lib:server_mrg_time(day),
    case is_integer(Time) of
        true ->
            rtn(Cond, comp(Op, Time, Val), ?T("合服天数不对"));
        _ ->
            true
    end;

%% 累计充值金额判断
check(Cond = #condition{label = charge_sum, op = Op, val = Val}, Role) ->
    AllCharge = charge_misc:charge_sum(Role),
    case is_integer(AllCharge) of
        true ->
            rtn(Cond, comp(Op, AllCharge, Val), ?T("累计充值金额不符合要求"));
        _ ->
            true
    end;

%% 容错处理
check(Cond, _Role) ->
    ?ERR("不支持的判定条件: ~w ~w", [Cond, util:get_stacktrace()]),
    rtn(Cond, false, ?T("不支持的判定条件")).

%% 执行比较
comp(ue, Val, TargetVal) -> Val =/= TargetVal;
comp(eq, Val, TargetVal) -> Val =:= TargetVal;
comp(lt, Val, TargetVal) -> Val < TargetVal;
comp(gt, Val, TargetVal) -> Val > TargetVal;
comp(le, Val, TargetVal) -> Val =< TargetVal;
comp(ge, Val, TargetVal) -> Val >= TargetVal;
comp(include, L, TargetVal) -> lists:member(TargetVal, L);
comp(not_in, L, TargetVal) -> lists:member(TargetVal, L) =:= false.

%% 消息处理
msg(Msg, ue, Val) -> util:fbin(?T("~ts，必须不等于~w"), [Msg, Val]);
msg(Msg, eq, Val) -> util:fbin(?T("~ts，必须等于~w"), [Msg, Val]);
msg(Msg, lt, Val) -> util:fbin(?T("~ts，必须小于~w"), [Msg, Val]);
msg(Msg, gt, Val) -> util:fbin(?T("~ts，必须大于~w"), [Msg, Val]);
msg(Msg, le, Val) -> util:fbin(?T("~ts，必须小于等于~w"), [Msg, Val]);
msg(Msg, ge, Val) -> util:fbin(?T("~ts，必须大于等于~w"), [Msg, Val]);
msg(Msg, include, _Val) -> Msg;
msg(Msg, not_in, _Val) -> Msg.

%% 处理返回值
rtn(_Cond, true, _Msg) -> true;
rtn(Cond = #condition{}, false, Msg) ->
    case Cond#condition.msg =:= <<>> of
        true -> {false, Cond#condition{msg = Msg}};
        false -> {false, Cond}
    end;
rtn(Cond, false, _Msg) ->
    {false, Cond}.
