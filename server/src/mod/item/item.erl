%%----------------------------------------------------
%% 物品处理接口
%% @author shawn
%% @end
%%----------------------------------------------------
-module(item).
-export([
        make/3
        ,make/4
        ,make/1
        ,use_normal/5
        ,check_expire/1
        ,check_expire/2
        ,check_start/1
        ,attr/2
        ,login/1
        ,match/3
        ,make_expire/3
        ,match_update/2
        ,make_cond/4
        ,check/1
    ]
).

-include("common.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("role.hrl").
-include("condition.hrl").
-include("package.hrl").
-include("log.hrl").
-include("timer.hrl").

%% @doc 登陆检测过期物品,仅需检测
-spec login(Role::#role{}) -> {ok, NewRole::#role{}}.
login(Role) ->
    NRole = overdue(Role),
    {ok, set_timer(NRole)}.

%% @doc 生成一个物品
-spec make(BaseId :: pos_integer(), Bind :: ?true | ?false, Quantity :: pos_integer()) -> false | {ok, [Item::#item{}]}.
make(BaseId, Bind, Quantity) ->
    make(#item_make_args{base_id = BaseId, bind = Bind, quantity = Quantity, flag = util:get(role_item_make_flag, default_iflag)}).
make(BaseId, Bind, Quantity, Flag) ->
    make(#item_make_args{base_id = BaseId, bind = Bind, quantity = Quantity, flag = Flag}).
make({BaseId, Bind, Quantity}) ->
    make(#item_make_args{base_id = BaseId, bind = Bind, quantity = Quantity});
make({BaseId, Bind, Quantity, Flag}) ->
    make(#item_make_args{base_id = BaseId, bind = Bind, quantity = Quantity, flag = Flag});
make(Item = #item{}) -> {ok, [Item]};
make(#item_make_args{quantity = 0}) -> false;
make(#item_make_args{base_id = BaseId, bind = _Bind, quantity = Quantity, flag = Flag}) ->
    Bind = ?true,  %% 先设置所有物品为绑定的
    case item_data:get(BaseId) of
        #item_base{type = ?item_type_numeric} ->
            ?ERR("生成错误的道具[BaseId:~w] From:~w flag=~w",[BaseId, util:get_stacktrace(), Flag]),
            false;
        #item_base{quality = Quality, use_count = UseCount, eqm_set = SetId, career = Career, ext = Ext, attr = Attr, type = Type, condition = _Condition, overlap = OverLap, expire_type = OldExpireType, expire_time = OldExpireTime} ->
            {ExpireType, ExpireTime} = make_expire(BaseId, OldExpireType, OldExpireTime),
            {MainAttr, Score} = case lists:keyfind(main_attr, 1, Ext) of
                           false -> {[], 0};
                           {_, MainAttrTemp} -> {MainAttrTemp, partner_lib:get_eqm_score(MainAttrTemp)}
                       end,
            ItemT = #item{ver = ?item_ver, extra = [{?item_extra_pet_item_use_count, UseCount}], set_id = SetId, career = Career, score = Score, all_score = Score, bind = Bind, base_id = BaseId, main_attr = MainAttr, quality = Quality, attr = Attr, quantity = Quantity, type = Type, expire_type = ExpireType, expire_time = ExpireTime},
            case Quantity =< OverLap of
                true ->
                    Item0 = partner_artifact:init(ItemT, init_skill, init_attr),
                    NewItem = partner_holy_eqm:init(Item0),
                    {ok, [NewItem]};
                false ->
                    do_make(ItemT#item{quantity = OverLap}, OverLap, Quantity, [])
            end;
        _Err ->
            false
    end;
make(ItemInfo) when is_list(ItemInfo) -> makes(ItemInfo, []);
make(_Unkown) -> ?ERR("生成一个物品错误Err:~w", [_Unkown]), false.

makes([], Items) -> {ok, Items};
makes([H | Rest], Items) ->
    NewItems = case make(H) of
                   {ok, AddItems} ->
                       AddItems ++ Items;
                   _ -> Items
               end,
    makes(Rest, NewItems).

%% @doc 使用普通物品
-spec use_normal(Role::#role{}, Item::#item{}, ItemBase::#item_base{}, Num::pos_integer(), Args::tuple()) ->
    {false, Reason::bitstring()} | {ok, NewRole::#role{}}.
use_normal(Role, _Item, ItemBase = #item_base{effect = Effect}, Num, Args) ->
    case item_effect:do(Effect, ItemBase, Role, Num, Args) of
        {ok, NewRole} ->
            item_effect:msg(ItemBase, Num, NewRole),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 检测物品现在是否过期
-spec check_expire(Item::#item{}) -> true | false.
check_expire(#item{expire_type = ?item_expire_null}) -> false;
check_expire(#item{expire_type = ?item_expire_startdate}) -> false;
check_expire(#item{expire_type = ?item_expire_starttime}) -> false;
check_expire(#item{expire_type = ?item_expire_puton_enddate}) -> false;
check_expire(#item{expire_type = ?item_expire_puton_endtime}) -> false;
check_expire(#item{base_id = BaseId, expire_time = 0}) ->
    ?ERR("[~w]的过期时间设置错误",[BaseId]),
    false;
check_expire(#item{expire_time = EndTime}) ->
    Now = date:unixtime(),
    Now >= EndTime.

%% @doc 检测物品过期时间是否超过指定时间
-spec check_expire(Now::pos_integer(), Item::#item{}) -> true | false.
check_expire(_Now, #item{expire_type = ?item_expire_null}) -> false;
check_expire(_Now, #item{expire_type = ?item_expire_startdate}) -> false;
check_expire(_Now, #item{expire_type = ?item_expire_starttime}) -> false;
check_expire(_Now, #item{expire_type = ?item_expire_puton_enddate}) -> false;
check_expire(_Now, #item{expire_type = ?item_expire_puton_endtime}) -> false;
check_expire(_Now, #item{base_id = BaseId, expire_time = 0}) ->
    ?ERR("[~w]的过期时间设置错误",[BaseId]),
    false;
check_expire(Now, #item{expire_time = EndTime}) ->
    Now >= EndTime.

%% @doc 检测物品现在是否开启
-spec check_start(Item::#item{}) -> true | false.
check_start(#item{expire_type = ?item_expire_null}) -> true;
check_start(#item{expire_type = ?item_expire_enddate}) -> true;
check_start(#item{expire_type = ?item_expire_endtime}) -> true;
check_start(#item{expire_type = ?item_expire_puton_endtime}) -> true;
check_start(#item{expire_type = ?item_expire_puton_enddate}) -> true;
check_start(#item{base_id = BaseId, expire_time = 0}) ->
    ?ERR("[~w]的开启时间设置错误",[BaseId]),
    false;
check_start(#item{expire_time = StartTime}) ->
    Now = date:unixtime(),
    Now >= StartTime.

%% @doc 获取物品基础信息
-spec attr(Atom, Item::#item{} | pos_integer()) -> bitstring() | list() | non_neg_integer() when
    Atom :: name | set_id | base_attr | effect.
attr(name, #item{base_id = BaseId}) ->
    case item_data:get(BaseId) of
        #item_base{name = Name} -> Name;
        _ ->
            ?ERR("发现错误的道具,[~w]",[BaseId]),
            ?T("未知物体")
    end;
attr(name, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{name = Name} -> Name;
        _ ->
            ?ERR("发现错误的道具,[~w]",[BaseId]),
            ?T("未知物体")
    end;
attr(base_attr, #item{base_id = BaseId}) ->
    case item_data:get(BaseId) of
        #item_base{attr = Attr} -> Attr;
        _ -> []
    end;
attr(base_attr, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{attr = Attr} -> Attr;
        _ -> []
    end;
attr(effect, #item{base_id = BaseId}) ->
    case item_data:get(BaseId) of
        #item_base{effect = Effect} -> Effect;
        _ -> []
    end;
attr(effect, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{effect = Effect} -> Effect;
        _ -> []
    end;
attr(type, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{type = Type} -> Type;
        _ -> 0
    end;
attr(quality, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{quality = Quality} -> Quality;
        _ -> 0
    end;
attr(use_type, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{use_type = UseType} -> UseType;
        _ -> ?item_use_not
    end;
attr(expire, BaseId) ->
    case item_data:get(BaseId) of
        #item_base{expire_type = ExpireType, expire_time = ExpireTime} ->
            {ExpireType, ExpireTime};
        _ ->
            {0, 0}
    end.

%% @doc 匹配物品额外字段的属性
-spec match(ExtraVal::pos_integer(), #item{}, DefaultVal::non_neg_integer()) -> Val::non_neg_integer().
match(_Err, _, Val) ->
    ?ERR("匹配不存在的字段:~w",[_Err]),
    Val.

%% @doc 更新物品额外字段的属性
-spec match_update({pos_integer(), pos_integer() | bitstring()}, #item{}) -> #item{}.
match_update(_Err, Item) ->
    ?ERR("匹配更新不存在:~w",[_Err]),
    Item.

%% -----------------------------------------------
%% 内部
%% -----------------------------------------------

%% 检测装备的过期
%%do_login(RoleId, Now, Eqm) ->
%%    do_login(RoleId, Now, Eqm, []).
%%
%%do_login(_RoleId, _Now, [], Eqm) -> Eqm;
%%do_login(RoleId, Now, [Item = #item{} | T], Eqm) ->
%%    case check_expire(Now, Item) of
%%        true ->
%%            notice_expire(RoleId, Item),
%%            do_login(RoleId, Now, T, Eqm);
%%        false ->
%%            do_login(RoleId, Now, T, [Item | Eqm])
%%    end.
%%
%%notice_expire({_RoleId, _Platform, _ZoneI}, _Item) ->
%%    ok.

get_expire_items(_Now, [], ExpireItems) ->
    ExpireItems;
get_expire_items(Now, [Item = #item{} | T], ExpireItems) ->
    case check_expire(Now, Item) of
        true ->
            get_expire_items(Now, T, [Item | ExpireItems]);
        false ->
            get_expire_items(Now, T, ExpireItems)
    end.

%% @doc 过期检查
-spec check(#role{}) -> {ok, #role{}}.
check(Role) ->
    ?DEBUG("~ts进行物品过期检查", [Role#role.name]),
    NRole = overdue(Role),
    {ok, set_timer(NRole)}.

set_timer(Role = #role{p_bag = #package{items = Items}}) ->
    Now = date:unixtime(),
    case [ExpireTime - Now || #item{expire_time = ExpireTime, expire_type = ExpireType} <- Items, ExpireTime > 0, ExpireType == ?item_expire_endtime orelse ExpireType == ?item_expire_enddate] of
        [] -> Role;
        TL ->
            T = max(1, lists:min(TL)),
            role_timer:set(#timer{id = item_expire_check_timer, timeout = T * 1000, m = ?MODULE, f = check, a = []}, Role)
    end.

%% 过期处理
overdue(Role = #role{p_bag = #package{items = Items}}) ->
    Now = date:unixtime(),
    LossItems = get_expire_items(Now, Items, []),
    AllLossId = [{IdT, NumT} || #item{id = IdT, quantity = NumT} <- LossItems],
    Loss = format:val_to_loss(AllLossId, item_expire),
    case role_gain:do(Role, Loss) of
        {ok, NRole} ->
            log:log_gain(Loss, Role, NRole, ?LS("物品过期"), util:fbin("过期物品 ~w", [LossItems])),
            NRole;
        _ ->
            Role
    end.

%% 产生新的限制等级和职业
make_cond(Lev, Career, Sex, Condition) ->
    {LevCond, NewLev} = case Lev >= 0 of
        true -> {[#condition{label = lev, op = ge, val = Lev}], Lev};
        false -> {[], 0}
    end,
    {CareerCond, NewCareer} = case Career >= ?career_min andalso Career =< ?career_max of
        true -> {[#condition{label = career, op = eq, val = Career}], Career};
        false -> {[#condition{label = career, op = eq, val = ?career_normal}], ?career_normal}
    end,
    {SexCond, NewSex} = case Sex >= ?sex_min andalso Sex =< ?sex_max of
        true -> {[#condition{label = sex, op = eq, val = Sex}], Sex};
        false -> {[], ?sex_unknown}
    end,
    {LevCond ++ CareerCond ++ SexCond ++ Condition, NewLev, NewCareer, NewSex}.

%% 产生过期信息字段
make_expire(_, ?item_expire_null, 0) -> {0, 0};
make_expire(_BaseId, _, 0)  ->
    ?ERR("[~w]的过期时间设置错误",[_BaseId]),
    {0, 0};
%% ============================
%% 穿戴判定 先置空时间,使用的时候再去读item表重新获取,
%% 穿戴判定-倒计时
make_expire(_BaseId, ?item_expire_puton_endtime, _Minute)  ->
    {?item_expire_puton_endtime, 0};
%% 穿戴判定-指定日期
make_expire(_BaseId, ?item_expire_puton_enddate, _Data)  ->
    {?item_expire_puton_enddate, 0};

%% 获得判定-倒计时
make_expire(_BaseId, ?item_expire_endtime, Minute)  ->
    EndTime = date:unixtime() + Minute * 60,
    {?item_expire_endtime, EndTime};
make_expire(_BaseId, ?item_expire_starttime, Minute)  ->
    StartTime = date:unixtime() + Minute * 60,
    {?item_expire_starttime, StartTime};
%% 获得判定-按照日期
make_expire(_BaseId, ?item_expire_enddate, {{Year,Month,Day},{Hour, Minute, Seconds}})  ->
    case date:datetime_to_seconds({{Year,Month,Day},{Hour, Minute, Seconds}}) of
        false ->
            ?ERR("[~w]的过期时间设置错误",[_BaseId]),
            {0, 0};
        End -> {?item_expire_enddate, End}
    end;
make_expire(_BaseId, ?item_expire_startdate, {{Year,Month,Day},{Hour, Minute, Seconds}})  ->
    case date:datetime_to_seconds({{Year,Month,Day},{Hour, Minute, Seconds}}) of
        false ->
            ?ERR("[~w]的开启时间设置错误",[_BaseId]),
            {0, 0};
        Start -> {?item_expire_startdate, Start}
    end;
make_expire(_BaseId, _, _)  -> ?ERR("[~w]的过期时间设置错误",[_BaseId]).

%% @doc 大于堆叠数时产生物品
do_make(_BaseItem, _OverLap, 0, Items) ->
    {ok, Items};
do_make(BaseItem, OverLap, Quantity, Items)
  when Quantity >= OverLap ->
    %% 处理同类属性有差异物品的属性计算 如神器在批量获取多件时 要在这里重新初始化被动技能 不然批量的神器技能都是一样的
    Item0 = partner_artifact:init(BaseItem, init_skill, init_attr),
    NewItem = partner_holy_eqm:init(Item0),
    do_make(BaseItem, OverLap, Quantity - OverLap, [NewItem | Items]);
do_make(BaseItem, OverLap, Quantity, Items)
  when OverLap > Quantity ->
    %% 根据不同类型对道具进行初始化
    NItem = partner_artifact:init(BaseItem, init_skill, init_attr),
    Item0 = partner_holy_eqm:init(NItem),
    NewItem = Item0#item{quantity = Quantity},
    do_make(BaseItem, OverLap, 0, [NewItem | Items]).
