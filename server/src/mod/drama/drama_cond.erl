%%----------------------------------------------------
%% 剧情条件校验模块
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(drama_cond).
-export([check_guide_cond/2, check_guide_tri_cond/2, check/3, check/4]).

-include("common.hrl").
-include("role.hrl").
-include("condition.hrl").
-include("trigger.hrl").
-include("pos.hrl").
-include("combat.hrl").
-include("dungeon.hrl").
-include("partner.hrl").
-include("assets.hrl").
-include("item.hrl").
-include("var.hrl").
-include("star.hrl").
-include("adventure.hrl").
-include("drama.hrl").
-include("checkin.hrl").
-include("login_days.hrl").
-include("charge.hrl").
-include("home.hrl").

%% @doc 判断引导条件是否还成立
-spec check_guide_cond(pos_integer(), #role{}) -> true | false.
check_guide_cond(GuideId, Role) ->
    case do_check_guide_cond(drama_data:get_guide(GuideId), Role) of
        true -> true;
        {false, _Cond} -> ?DEBUG("引导[~w]条件[~w]不再满足", [GuideId, _Cond]), false;
        false -> ?DEBUG("引导[~w]条件不再满足", [GuideId]), false
    end.

%% @doc 判断引导条件是否还成立
-spec check_guide_tri_cond(tuple() | pos_integer(), #role{}) -> true | false.
check_guide_tri_cond(GuideId, Role) ->
    case do_check_guide_cond(drama_data:tri_guide_cond(GuideId), Role) of
        true -> true;
        {false, _Cond} -> ?DEBUG("引导[~w]条件[~w]不再满足", [GuideId, _Cond]), false;
        false -> ?DEBUG("引导[~w]条件不再满足", [GuideId]), false
    end.
do_check_guide_cond([], _Role) ->
    true;
do_check_guide_cond([I | T], Role) ->
    case do_check_guide_cond(I, Role) of
        true -> do_check_guide_cond(T, Role);
        false -> false
    end;
%% 要求伙伴数量满足指定值
do_check_guide_cond({partner_num, Op, Num}, #role{partner_bag = #partner_bag{partner_list = List}}) ->
    case Op of
        '>=' -> Num >= length(List);
        '=<' -> Num =< length(List);
        _ -> Num =:= length(List)
    end;
%% 要求存在指定伙伴
do_check_guide_cond({has_partner, Bid}, #role{partner_bag = #partner_bag{partner_list = List}}) ->
    lists:keymember(Bid, #partner.bid, List);
%% 要求指定物品数量大于等于指定值
do_check_guide_cond({item_num, Bid, Num}, #role{p_bag = Bag}) ->
    {_, Count} = package:count(by_base_id, Bid, Bag),
    Count >= Num;
%% 伙伴没有穿截过装备
do_check_guide_cond({partner_not_puton_eqm}, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    [1 || #partner{eqm = Eqm} <- Partners, Eqm =/= []] =:= [];
%% 指定英雄没有装备指定武器
do_check_guide_cond({partner_not_puton_eqm, Bid, ItemType}, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    case lists:keyfind(Bid, #partner.bid, Partners) of 
        false -> false;
        #partner{eqm = Eqm} -> not lists:keymember(ItemType, #item.type, Eqm) 
    end;
%% 没使用过快速作战
do_check_guide_cond({not_use_dungeon_fast_combat}, Role) ->
    var:get_var(Role, day, ?var_day_dungeon_fast_combat) == 0;
do_check_guide_cond({not_in_combat_type, CombatType}, Role) ->
    not combat_lib:in_type_combat(Role, CombatType);
do_check_guide_cond({lev, NeedLev}, #role{lev = Lev}) ->
    Lev >= NeedLev;

%% 判断铜钱数量
do_check_guide_cond({coin, NeedCoin}, #role{assets = #assets{coin = Coin}}) ->
    Coin >= NeedCoin;

%% 判断银币数量
do_check_guide_cond({silver_coin, NeedVal}, #role{assets = #assets{silver_coin = Val}}) ->
    Val >= NeedVal;

%% 星命塔开放到第几层
do_check_guide_cond({star_tower, NeedVal}, #role{m_star_tower = #m_star_tower{max_tower = Val}}) ->
    Val =:= NeedVal;

do_check_guide_cond(Cond, Role) ->
    ?ERR("角色[~ts]无法判断引导成立条件:~w", [Role#role.name, Cond]),
    true.

%% @doc 条件判断 采用'and'方式
-spec check(Conds::list(), Evt::tuple(), #role{}) -> true | false.
check(Conds, Evt, Role) ->
    check(Conds, 'and', Evt, Role).

%% @doc 条件判断
-spec check(Conds::list(), Type::atom(), Evt::tuple(), #role{}) -> true | false.
check([], 'or', _Evt, _Role) ->
    false;
check([], _Type, _Evt, _Role) ->
    true;
check([Cond | T], Type, Evt, Role) ->
    case do_check(Cond, Evt, Role) of
        true when Type =:= 'or' -> true;
        true -> check(T, Type, Evt, Role);
        false when Type =:= 'or' -> check(T, Type, Evt, Role);
        false -> false
    end.

%%--------------------------------------
%% 内部方法
%%--------------------------------------

%%-------And-------------------------------------
do_check(#condition{label = 'and', val = Conds}, Evt, Role) ->
    check(Conds, 'and', Evt, Role);

%%------Or---------------------------------------
do_check(#condition{label = 'or', val = Conds}, Evt, Role) ->
    check(Conds, 'or', Evt, Role);

%%-----not---------------------------------------
do_check(#condition{label = 'not', val = Conds}, Evt, Role) ->
    check(Conds, 'and', Evt, Role) =:= false;

%%----range--------------------------------------
do_check(#condition{label = range, val = {Val1, La, Val2}}, Evt, Role) ->
    do_check(#condition{label = La, op = ge, val = Val1}, Evt, Role) andalso do_check(#condition{label = La, op = le, val = Val2}, Evt, Role);

%%-----compare------------------------------------

%%%===================================================================
%%% 角色
%%%===================================================================

%% 升级
do_check(#condition{label = lev, op = Op, val = Val}, #evt_levup{lev = Lev}, _Role) ->
    comp(Op, Lev, Val);

do_check(#condition{label = lev, op = Op, val = Val}, _Evt, #role{lev = Lev}) ->
    comp(Op, Lev, Val);

%%%===================================================================
%%% 战斗
%%%===================================================================

%% @doc 杀死指定NPC
do_check(#condition{label = unit_base_id, op = Op, val = Val}, #evt_kill_npc{host_base_id = BaseId}, _Role) ->
    comp(Op, BaseId, Val);

%% @doc 被指定NPC杀死
do_check(#condition{label = unit_base_id, op = Op, val = Val}, #evt_kill_npc_lose{host_base_id = BaseId}, _Role) ->
    comp(Op, BaseId, Val);

%% @doc 挑战指定NPC
do_check(#condition{label = unit_base_id, op = Op, val = Val}, #evt_fight_unit{host_base_id = BaseId}, _Role) ->
    comp(Op, BaseId, Val);

%% @doc 点击指定单位
do_check(#condition{label = unit_base_id, op = Op, val = Val}, #evt_unit_click{base_id = BaseId}, _Role) ->
    comp(Op, BaseId, Val);

%% @doc 杀死指定NPC
do_check(#condition{label = unit_id, op = Op, val = Val}, #evt_kill_npc{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 被指定NPC杀死
do_check(#condition{label = unit_id, op = Op, val = Val}, #evt_kill_npc_lose{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 被指定NPC杀死
do_check(#condition{label = unit_id, op = Op, val = Val}, #evt_fight_unit{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 点击指定ID单位
do_check(#condition{label = unit_id, op = Op, val = Val}, #evt_unit_click{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 指定战斗准备
do_check(#condition{label = unit_base_id, op = Op, val = Val}, #evt_combat_drama{ext = Ext}, _CombatRole) ->
    BaseId = case lists:keyfind(unit, 1, Ext) of
                 {unit, {_UnitId, _UnitPid, HostBaseId}} -> HostBaseId;
                 _ -> 0
             end,
    comp(Op, BaseId, Val);

%% @doc 战斗准备
do_check(#condition{label = combat_ready}, #evt_combat_drama{step = Step}, _CombatRole) ->
    Step =:= in_ready;

%% @doc 战斗结束
do_check(#condition{label = combat_end}, #evt_combat_drama{step = Step}, _CombatRole) ->
    Step =:= stop;

%% @doc 出手次数
do_check(#condition{label = combat_round, op = Op, val = Val}, #evt_combat_drama{round = Round}, _CombatRole) ->
    comp(Op, Round, Val);
do_check(#condition{label = combat_round}, _Evt, _CombatRole) ->
    false;

%% @doc 指定战斗伙伴
do_check(#condition{label = fighter_partner, val = Val}, #evt_combat_drama{base_ids = BIds}, _CombatRole) ->
    lists:member(Val, BIds);
do_check(#condition{label = fighter_partner}, _Evt, _CombatRole) ->
    false;

%%%===================================================================
%%% 场景
%%%===================================================================

%% @doc 指定地图内
do_check(#condition{label = map_base_id, op = Op, val = Val}, _Evt, _Role = #role{pos = #pos{map_bid = BaseId}}) ->
    comp(Op, BaseId, Val);

%% @doc 指定X坐标
do_check(#condition{label = map_x, op = Op, val = Val}, _Evt, _Role = #role{pos = #pos{x = DestX}}) ->
    comp(Op, DestX, Val);

%% @doc 指定Y坐标
do_check(#condition{label = map_y, op = Op, val = Val}, _Evt, _Role = #role{pos = #pos{y = DestY}}) ->
    comp(Op, DestY, Val);

%% @doc 指定坐标范围
do_check(#condition{label = map_point, val = {{point, MapId, X, Y}, R}}, _Evt, #role{pos = #pos{map_bid = BaseId, x = DestX, y = DestY}}) ->
    MapId =:= BaseId andalso abs(X - DestX) < R andalso abs(Y - DestY) < R;


%%%===================================================================
%%% 任务
%%%===================================================================

%% @doc 接受指定任务
do_check(#condition{label = quest_id, op = Op, val = Val}, #evt_accept_quest{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 提交指定任务
do_check(#condition{label = quest_id, op = Op, val = Val}, #evt_commit_quest{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 完成指定任务
do_check(#condition{label = quest_id, op = Op, val = Val}, #evt_finish_quest{id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 提交指定任务
do_check(#condition{label = quest_id, op = Op, val = Val}, #evt_giveup_quest{id = Id}, _Role) ->
    comp(Op, Id, Val);


%%%===================================================================
%%% 道具
%%%===================================================================

%% @doc 使用物品
do_check(#condition{label = item_id, op = Op, val = Val}, #evt_use_item{base_id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 获得物品
do_check(#condition{label = item_id, op = Op, val = Val}, #evt_get_item{base_id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 删除物品
do_check(#condition{label = item_id, op = Op, val = Val}, #evt_del_item{base_id = Id}, _Role) ->
    comp(Op, Id, Val);

%% @doc 物品数量
do_check(#condition{label = item_num, op = Op, val = {Bid, NeedVal}}, _Evt, Role) ->
    {_, Count} = package:count(by_base_id, Bid, Role#role.p_bag),
    comp(Op, Count, NeedVal);

%% @doc 家具物品数量
do_check(#condition{label = home_item_num, op = Op, val = {Bid, NeedVal}}, _Evt, Role) ->
    {_, Count} = package:count(by_base_id, Bid, Role#role.p_home),
    comp(Op, Count, NeedVal);

%%%===================================================================
%%% 副本
%%%===================================================================

%% @doc 挂机收益秒数
do_check(#condition{label = hook_time, op = Op, val = NeedTime}, _Evt, #role{m_dungeon = #m_dungeon{acc_hook_time = AccHookTime}}) ->
    comp(Op, AccHookTime, NeedTime);

%%%===================================================================
%%% 功能
%%%===================================================================

%% 圣器
do_check(#condition{label = hallows_id, op = Op, val = NeedVal}, #evt_hallows_activate{id = BaseId}, _Role) ->
    comp(Op, BaseId, NeedVal);

%% 伙伴
do_check(#condition{label = partner_id, op = Op, val = NeedVal}, #evt_partner_levelup{bid = BaseId}, _Role) ->
    comp(Op, BaseId, NeedVal);

%% 伙伴等级
do_check(#condition{label = partner_lev, op = Op, val = {Bid, NeedVal}}, _Evt, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    case lists:keyfind(Bid, #partner.bid, Partners) of 
        #partner{lev = Val} ->
            comp(Op, Val, NeedVal);
        _ ->
            false
    end;

%% 拥有指定伙伴
do_check(#condition{label = has_partner, val = Bid}, _Evt, #role{partner_bag = #partner_bag{partner_list = List}}) ->
    lists:keymember(Bid, #partner.bid, List);

%% 拥有指定星级伙伴数量
do_check(#condition{label = partner_star_num, op = Op, val = {NeedStar, NeedVal}}, _Evt, #role{partner_bag = #partner_bag{partner_list = List}}) ->
    Val = length([Star || #partner{star = Star} <- List, Star >= NeedStar]),
    comp(Op, Val, NeedVal);

%% 伙伴未穿戴神装
do_check(#condition{label = partner_not_puton_holy_eqm}, _Evt, #role{partner_bag = #partner_bag{partner_list = List}}) ->
    [1 || #partner{holy_eqm = Eqm} <- List, Eqm =/= []] =:= [];

%% 指定伙伴等级
do_check(#condition{label = partner_break_lev, op = Op, val = {Bid, NeedVal}}, _Evt, #role{partner_bag = #partner_bag{partner_list = Partners}}) ->
    case lists:keyfind(Bid, #partner.bid, Partners) of 
        #partner{break_lev = Val} ->
            comp(Op, Val, NeedVal);
        _ ->
            false
    end;

%% 伙伴等级
do_check(#condition{label = partner_lev, op = Op, val = NeedVal}, #evt_partner_levelup{lev = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 完成剧情
do_check(#condition{label = drama_id, op = Op, val = DramaId}, #evt_broadcast_drama{base_id = BaseId}, _Role) ->
    comp(Op, BaseId, DramaId);

%% 完成引导
do_check(#condition{label = guide_id, op = Op, val = DramaId}, #evt_finish_guide{base_id = BaseId}, _Role) ->
    comp(Op, BaseId, DramaId);

%% 通关副本
do_check(#condition{label = dungeon, op = Op, val = DunId}, #evt_dungeon_pass{dungeon_id = BaseId}, _Role) ->
    comp(Op, BaseId, DunId);

%% 副本制作完成
do_check(#condition{label = dungeon, op = Op, val = DunId}, #evt_dungeon_make{dun_id = BaseId}, _Role) ->
    comp(Op, BaseId, DunId);

%% 副本快速作战
do_check(#condition{label = dungeon_fast_combat, op = Op, val = NeedVal}, _Evt, Role) ->
    Val = var:get_var(Role, day, ?var_day_dungeon_fast_combat),
    comp(Op, Val, NeedVal);

%% 通关星命塔
do_check(#condition{label = star_tower, op = Op, val = NeedVal}, #evt_star_tower_pass{tower = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 进入冒险房间
do_check(#condition{label = adventure_room, op = Op, val = NeedVal}, #evt_enter_adventure{room_id = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 进入冒险指定层
do_check(#condition{label = adventure_floor, op = Op, val = NeedVal}, #evt_enter_adventure{floor = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 发现某冒险事件
do_check(#condition{label = adventure_event, op = Op, val = NeedVal}, #evt_enter_adventure{evt_id = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 通关指定冒险事件
do_check(#condition{label = adv_evt_id, op = Op, val = NeedVal}, #evt_adventure_room_finish{evt_id = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 冒险房间完成
do_check(#condition{label = adv_room_id, op = Op, val = NeedVal}, #evt_adventure_room_finish{room_id = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 判断冒险情报值是否满足
do_check(#condition{label = energy, op = Op, val = NeedVal}, _evt, #role{assets = #assets{energy = Val}}) ->
    comp(Op, Val, NeedVal);

%% 判断是否领取超值首充
do_check(#condition{label = is_first_charge}, _evt, #role{m_charge = #m_charge{first_gift = FirstGift}}) ->
    case lists:keyfind(1, 1, FirstGift) of
        {_, ?charge_first_gift_gain} -> false;
        _ -> true
    end;

%% 判断是否领取超值首充
do_check(#condition{label = first_charge_ver, op = Op, val = NeedVal}, _evt, #role{m_charge = #m_charge{first_gift_ver = Val}}) ->
    comp(Op, Val, NeedVal);

%% 判断战斗类型
do_check(#condition{label = combat_type, op = Op, val = NeedVal}, #evt_combat_win{type = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 判断战斗类型
do_check(#condition{label = combat_type, op = Op, val = NeedVal}, #evt_combat_lose{type = Val}, _Role) ->
    comp(Op, Val, NeedVal);

%% 判断家具是否在家园
do_check(#condition{label = furniture_in_home, val = NeedVal}, _evt, #role{m_home = #m_home{list = List}}) ->
    lists:keymember(NeedVal, 1, List);

%% 判断是否未签到
do_check(#condition{label = is_checkin}, _Evt, #role{m_checkin = #m_checkin{status = Status}}) ->
    Status =:= ?checkin_status_none;

%% 判断是否未领取七日登陆
do_check(#condition{label = is_login_days}, _Evt, #role{m_login_days = #m_login_days{status_list = List}}) ->
    NewL = [1 || {_, ?login_days_status_act} <- List],
    case NewL of
        [_ | _] -> true;
        _ -> false
    end;

%% 判断是否进入过位面
do_check(#condition{label = secret_dun, op = Op, val = NeedVal}, _, Role) ->
    Val = var:get_var(Role, other, ?var_other_secret_dun_drama, ?false),
    comp(Op, Val, NeedVal);

%% 判断是否进入过位面改版
do_check(#condition{label = planes, op = Op, val = NeedVal}, _, Role) ->
    Val = var:get_var(Role, other, ?var_other_planes_drama, ?false),
    comp(Op, Val, NeedVal);
%%%===================================================================
%%% 其它
%%%===================================================================

%% @doc 在不在剧情中
do_check(#condition{label = in_plot, val = 0}, _Evt, #role{m_drama = #m_drama{play_list = L}}) ->
    L =:= [];
do_check(#condition{label = in_plot, val = 1}, _Evt, #role{m_drama = #m_drama{play_list = L}}) ->
    L =/= [];

%% @doc 全局变量判断
do_check(#condition{label = global_var, op = Op, val = {Key, Val}}, _Evt, _Role) ->
    comp(Op, get({plot_global_var, Key}), Val);

%% @doc 局部变量判断
do_check(#condition{label = fun_var, op = Op, val = {Key, Val}}, _Evt, _Role) ->
    comp(Op, get({plot_fun_var, Key}), Val);

%% @doc 选择动作值判断
do_check(#condition{label = select_val, op = Op, val = Val}, _Evt, _Role) ->
    comp(Op, get(plot_return_val), Val);

%% @doc 交由role_cond校验
do_check(#condition{label = Label, op = Op, val = Val}, _Evt, Role) when is_record(Role, role) ->
    role_cond:check(#condition{label = Label, op = Op, val = Val}, Role) =:= true;

%% @doc 容错处理
do_check(_Cond, _Evt, _Role) ->
    ?ERR("[~w]查找不到相关条件检验方式[Cond:~w][Evt:~w]", [element(1, _Role), _Cond, _Evt]),
    false.

%%-------------------------------------
%% 内部方法
%%-------------------------------------

%% @doc 执行比较
comp(eq, Val, TargetVal = [_ | _]) -> lists:member(Val, TargetVal);
comp(ue, Val, TargetVal) -> Val =/= TargetVal;
comp(eq, Val, TargetVal) -> Val =:= TargetVal;
comp(lt, Val, TargetVal) -> Val < TargetVal;
comp(gt, Val, TargetVal) -> Val > TargetVal;
comp(le, Val, TargetVal) -> Val =< TargetVal;
comp(ge, Val, TargetVal) -> Val >= TargetVal;
comp(include, Val, TargetVal) -> lists:member(Val, TargetVal);
comp(not_in, Val, TargetVal) -> not lists:member(Val, TargetVal);
comp(range, Val, {MinVal, MaxVal}) -> Val >= MinVal andalso Val =< MaxVal;
comp(_Op, _Val, _TargetVal) ->
    ?ERR("非法比较符：[~w]", [_Op]),
    false.
