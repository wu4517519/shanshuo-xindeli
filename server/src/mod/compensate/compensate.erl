%%----------------------------------------------------
%% 补偿方案
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(compensate).
-export([
    login/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("log.hrl").
-include("charge.hrl").
-include("vip.hrl").
-include("assets.hrl").

login(Role = #role{lev = Lev}) when Lev < 5 ->
    {ok, var:set_var(Role, other, ?var_other_role_compensate, 1)};
login(Role = #role{id = RoleId, m_vip = #m_vip{lev = VipLev}}) ->
    IsComp = var:get_var(Role, other, ?var_other_role_compensate, 0),
    NewRole =
    case IsComp =:= 0 of
        true ->
            Gold = charge_misc:charge_sum(Role),
            VipReward = vip_reward(VipLev),
            Items = VipReward ++ [{?assets_gold, Gold}],
            role:apply(async, Role#role.pid, {mail, send, [{?T("游戏调整补偿"), ?T("为优化广大冒险者大人们的推图体验，本次更新大幅降低了出击推图副本难度，为平衡整体节奏问题，同步对英雄战力结构进行调整，更新后可能会产生战斗力下降的情况，对您造成的影响表示抱歉，特奉上丰厚的更新补偿："), items, Items, ?mail_remark_compensate}]}),
            var:set_var(Role, other, ?var_other_role_compensate, 1);
        _ ->
            Role
    end,
    {ok, NewRole}.

vip_reward(0) -> [{32000, 5},  {11, 200},  {10003, 1}];
vip_reward(1) -> [{32000, 5},  {11, 200},  {10003, 1}];
vip_reward(2) -> [{32000, 10}, {11, 300},  {10003, 1}];
vip_reward(3) -> [{32000, 15}, {11, 500},  {10003, 1}];
vip_reward(4) -> [{32000, 20}, {11, 800},  {10003, 2}];
vip_reward(5) -> [{32002, 8},  {11, 1200}, {10003, 2}];
vip_reward(6) -> [{32002, 10}, {11, 1600}, {10003, 2}];
vip_reward(7) -> [{32002, 12}, {11, 2000}, {10003, 3}];
vip_reward(8) -> [{32002, 15}, {11, 2400}, {10003, 3}];
vip_reward(9) -> [{32001, 6},  {11, 2800}, {10003, 3}];
vip_reward(10) ->[{32001, 8},  {11, 3200}, {10003, 4}];
vip_reward(11) ->[{32001, 10}, {11, 3600}, {10003, 4}];
vip_reward(12) ->[{32001, 12}, {11, 4000}, {10003, 4}];
vip_reward(13) ->[{32001, 14}, {11, 4400}, {10003, 4}];
vip_reward(14) ->[{32001, 16}, {11, 4800}, {10003, 4}];
vip_reward(15) ->[{32001, 18}, {11, 520},  {10003, 4}];
vip_reward(_) ->[].

%%do_ref_money([], Acc) ->
%%    Acc;
%%do_ref_money([{PackageId, Num} | Rest], Acc) ->
%%    case charge_data:get(PackageId) of
%%        #charge_data{val = Rmb} ->
%%            NewAcc = Acc + Rmb * Num,
%%            do_ref_money(Rest, NewAcc);
%%        _ ->
%%            do_ref_money(Rest, Acc)
%%    end.