%%----------------------------------------------------
%% 存储空间相关处理
%% @author shawn
%% @end
%%----------------------------------------------------

-module(package).
-export([
        init/1
        ,login/1
        ,free/1
        ,del/3
        ,find/3
        ,count/3
        ,find_bind_unbind/2
        ,fetch/3
        ,fresh_item/4
        ,fresh_eqm/3
        ,replace_item/4
        ,check_pos/4
        ,push_item_info/3
        ,push_gain/2
        ,overlap/4
        ,overlap_not_push/4
        ,add_auto_overlap/2
        ,add_volume/2
        ,push_package_volume/2
        ,gm_do_ref_bag/0
    ]
).

-include("common.hrl").
-include("role.hrl").
-include("package.hrl").
-include("item.hrl").
-include("trigger.hrl").
-include("link.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("assets.hrl").
-include("var.hrl").

%% @doc 在线玩家执行方法 修改基础背包数量
-spec gm_do_ref_bag() -> ok.
gm_do_ref_bag() ->
    role_group:apply(world, {?MODULE, login, []}).

%% @doc 角色初始化
-spec init(Atom) -> #package{} when Atom :: bag | store | eqm | pet.
init(bag) -> #package{type = ?package_type_bag, volume = ?package_bag_size, free_cell = ?free_cell(1, ?package_bag_size)};
init(eqm) -> #package{type = ?package_type_eqm, volume = ?package_eqm_size, free_cell = ?free_cell(1, ?package_eqm_size)};
init(pet) -> #package{type = ?package_type_pet, volume = ?package_bag_size, free_cell = ?free_cell(1, ?package_bag_size)};
init(home) -> #package{type = ?package_type_home, volume = ?package_bag_size, free_cell = ?free_cell(1, ?package_bag_size)}.

%% @doc 背包登录处理
-spec login(#role{}) -> {ok, #role{}} | ok.
login(Role = #role{p_bag = Bag = #package{volume = Volume, free_cell = FreeCell}, p_eqm = EqmBag = #package{volume = EmqVolume, free_cell = EqmFreeCell, open_times = OpenTimes},
    pet_bag = PetBag = #package{volume = PetVolume}}) ->
    DefVolume = ?package_bag_size,
    Role1 =
    case DefVolume > Volume of 
        true ->
            Role#role{p_bag = Bag#package{volume = DefVolume, free_cell = FreeCell ++ lists:seq(Volume + 1, DefVolume)}};
        _ ->
            Role
    end,
    NPetVolume = ?package_bag_size,
    Role2 =
        case NPetVolume > PetVolume of
            true ->
                NRoleT = Role1#role{pet_bag = PetBag#package{volume = NPetVolume, free_cell = FreeCell ++ lists:seq(PetVolume + 1, NPetVolume)}},
                package:push_package_volume(NRoleT, ?package_type_pet),
                NRoleT;
            _ ->
                Role1
        end,
    NewEmqVolume = min(?package_eqm_size + OpenTimes * ?package_eqm_vol_unit, ?package_eqm_max_size),
    case NewEmqVolume > EmqVolume of
        true ->
            NewRole = Role2#role{p_eqm = EqmBag#package{volume = NewEmqVolume, free_cell = EqmFreeCell ++ lists:seq(EmqVolume + 1, NewEmqVolume)}},
            package:push_package_volume(NewRole, ?package_type_eqm),
            {ok, NewRole};
        _ ->
            {ok, Role2}
    end.

%% @doc 查看空格子数
-spec free(#package{}) -> non_neg_integer().
free(#package{free_cell = Cell}) -> length(Cell).

%% @doc 道具处理堆叠 当前角色进程调用
-spec overlap(Package, BaseId, Bind, Num) -> {false, bitstring()} | full | {ok, NewPackage, AddItems, RefItems} when
        Package :: #package{},
        BaseId :: pos_integer(),
        Bind :: 0..1,
        Num :: pos_integer(),
        NewPackage :: #package{},
        AddItems :: [#item{}],
        RefItems :: [#item{}].

overlap(Package, ItemBaseId, Bind, Num) ->
    MakeArgs = #item_make_args{base_id = ItemBaseId, bind = Bind, quantity = Num},
    overlap(Package, MakeArgs).
overlap(Package = #package{type = Type}, MakeArgs = #item_make_args{}) ->
    case overlap_not_push(Package, MakeArgs, []) of
        {ok, NewPackage, AddItems, RefItems} ->
            package:push_item_info(add, get('@conn_pid'), [{Type, AddItems}]),
            package:push_item_info(update, get('@conn_pid'), [{Type, RefItems}]),
            {ok, NewPackage, AddItems, RefItems};
        Ret -> Ret
    end.

%% @doc 道具处理堆叠 当前角色进程调用 不推送
-spec overlap_not_push(Package, BaseId, Bind, Num) -> {false, bitstring()} | full | {ok, NewPackage, AddItems, RefItems} when
        Package :: #package{},
        BaseId :: pos_integer(),
        Bind :: 0..1,
        Num :: pos_integer(),
        NewPackage :: #package{},
        AddItems :: [#item{}],
        RefItems :: [#item{}].
overlap_not_push(Package, ItemBaseId, Bind, Num) ->
    MakeArgs = #item_make_args{base_id = ItemBaseId, bind = Bind, quantity = Num, flag = util:get(role_item_make_flag, default_iflag)},
    overlap_not_push(Package, MakeArgs, []).
overlap_not_push(Package, Items) ->
    overlap_not_push(Package, Items, []).
overlap_not_push(Package, MakeArgs = #item{base_id = ItemBaseId, quantity = Num, bind = Bind}, RefItems) ->
    case item_data:get(ItemBaseId) of
        #item_base{overlap = Overlap} when Overlap > 1 ->
            overlap_not_push(Package, #item_make_args{base_id = ItemBaseId, quantity = Num, bind = Bind});
        #item_base{overlap = 1} ->
            case do_add_no_push_base_id(Package, [MakeArgs], []) of
                {ok, NewPackage, AddItems} ->
                    {ok, NewPackage, AddItems, RefItems};
                Ret -> Ret
            end;
        Err ->
            ?ERR("未知的堆叠物品[item_base_id:~w][Err:~w]", [ItemBaseId, Err]),
            {false, ?T("无法进行堆叠")}
    end;
overlap_not_push(Package = #package{items = Items}, MakeArgs0 = #item_make_args{base_id = ItemBaseId, quantity = Num}, RefItems) when Num >= 1 ->
    MakeArgs = MakeArgs0#item_make_args{bind = ?true}, %% 当前强制绑定处理
    case item_data:get(ItemBaseId) of
        ItemData = #item_base{overlap = Overlap} when Overlap > 1 ->
            case get_overlap_item(Items, ItemData, MakeArgs) of
                MinPosItem = #item{id = Id, quantity = Q} when Q + Num > Overlap ->
                    OverlapItem = MinPosItem#item{quantity = Overlap},
                    NewItems = lists:keyreplace(Id, #item.id, Items, OverlapItem),
                    put(role_gain_items, [MinPosItem#item{quantity = Num} | get(role_gain_items)]), %% 记录新增物品数量
                    overlap_not_push(Package#package{items = NewItems}, MakeArgs#item_make_args{quantity = Num + Q - Overlap}, [OverlapItem | RefItems]);
                MinPosItem = #item{id = Id, quantity = Q} ->
                    OverlapItem = MinPosItem#item{quantity = Q + Num},
                    NewItems = lists:keyreplace(Id, #item.id, Items, OverlapItem),
                    put(role_gain_items, [MinPosItem#item{quantity = Num} | get(role_gain_items)]), %% 记录新增物品数量
                    {ok, Package#package{items = NewItems}, [], [OverlapItem | RefItems]};
                _ ->
                    case do_add_no_push_base_id(Package, [MakeArgs], []) of
                        {ok, NewPackage, AddItems} ->
                            {ok, NewPackage, AddItems, RefItems};
                        Ret -> Ret
                    end
            end;
        #item_base{overlap = 1} ->
            case do_add_no_push_base_id(Package, [MakeArgs], []) of
                {ok, NewPackage, AddItems} ->
                    {ok, NewPackage, AddItems, RefItems};
                Ret -> Ret
            end;
        Err ->
            ?ERR("未知的堆叠物品[item_base_id:~w][Err:~w]", [ItemBaseId, Err]),
            {false, ?T("无法进行堆叠")}
    end.

get_overlap_item(Items, ItemData, PackArgs) ->
    get_overlap_item(Items, ItemData, PackArgs, 0).

get_overlap_item([], _ItemData, _MakeArgs, 0) -> false;
get_overlap_item([], _ItemData, _MakeArgs, MinPosItem) -> MinPosItem;
get_overlap_item(
    [#item{step = OldStep} | T],
    ItemData,
    MakeArgs = #item_make_args{step = Step},
    MinPosItem
 ) when Step =/= OldStep ->
    get_overlap_item(T, ItemData, MakeArgs, MinPosItem);
get_overlap_item(
    [Item = #item{base_id = ItemBaseId, bind = Bind, quantity = Q} | T],
    ItemBase = #item_base{overlap = Overlap},
    MakeArgs = #item_make_args{base_id = ItemBaseId, bind = Bind},
    0
 ) when Q < Overlap -> %% 初次尝试
    get_overlap_item(T, ItemBase, MakeArgs, Item);
get_overlap_item(
    [Item = #item{pos = Pos1, base_id = ItemBaseId, bind = Bind, quantity = Q} | T],
    ItemBase = #item_base{overlap = Overlap},
    MakeArgs = #item_make_args{base_id = ItemBaseId, bind = Bind},
    #item{pos = Pos2}
 ) when Q < Overlap andalso Pos1 < Pos2 ->
    get_overlap_item(T, ItemBase, MakeArgs, Item);

get_overlap_item([_ | T], ItemBase, MakeArgs, MinPosItem) ->
    get_overlap_item(T, ItemBase, MakeArgs, MinPosItem).

%% @doc 物品自动堆叠
-spec add_auto_overlap([tuple()], #package{}) -> {ok, #package{}, RefL::list(), AddL::list()} | false | false.
add_auto_overlap(ItemInfo, Package) ->
    do_add_auto_overlap(ItemInfo, Package, [], []).
do_add_auto_overlap([], Package, RefL, AddL) ->
    {ok, Package, RefL, AddL};
do_add_auto_overlap([{BaseId, Bind, Num} | T], Package, RefL, AddL) ->
    case overlap_not_push(Package, BaseId, Bind, Num) of
        {ok, NewPackage, AddItems, RefItems} ->
            do_add_auto_overlap(T, NewPackage, RefItems ++ RefL, AddItems ++ AddL);
        Ret -> Ret
    end;
do_add_auto_overlap([I = #item{} | T], Package, RefL, AddL) ->
    case overlap_not_push(Package, I) of
        {ok, NewPackage, AddItems, RefItems} ->
            do_add_auto_overlap(T, NewPackage, RefItems ++ RefL, AddItems ++ AddL);
        Ret -> Ret
    end;
do_add_auto_overlap([H = #item_make_args{} | T], Package, RefL, AddL) ->
    case overlap_not_push(Package, H, []) of
        {ok, NewPackage, AddItems, RefItems} ->
            do_add_auto_overlap(T, NewPackage, RefItems ++ RefL, AddItems ++ AddL);
        Ret -> Ret
    end.

%% @doc 删除包裹里面的物品
%% <div>删除身上装备仅产生Dellist, 不会产生Freshlist</div>
-spec del(Flag, #package{}, ItemInfo) -> {false, bitstring(), tuple()} | {ok, #package{}, DelList, FreshList} | {ok, #package{}, DelList} when
    Flag :: by_id | by_base_id,
    ItemInfo :: [{ItemId, non_neg_integer()}] | [{ItemBaseId, non_neg_integer()}],
    ItemId :: non_neg_integer(),
    ItemBaseId ::non_neg_integer(),
    DelList :: [#item{}],
    FreshList ::[#item{}].
del(by_id, Package, ItemInfo) ->
    del_by_id(Package, ItemInfo);
del(by_base_id, Package, ItemInfo) ->
    del_by_base_id(Package, ItemInfo);
del(by_base_id_all, Package, ItemInfo) ->
    del_all_by_base_id(Package, ItemInfo).

%% @doc 按照ID查询物品
-spec fetch(Pack, pos_integer(), #role{}) -> {ok, #item{}} | false when
    Pack :: ?package_type_bag | ?package_type_store | ?package_type_eqm | ?package_type_pet | ?package_type_home.
fetch(?package_type_bag, Id, #role{p_bag = #package{items = Items}}) ->
    case lists:keyfind(Id, #item.id, Items) of
        Item = #item{id = Id} -> {ok, Item};
        false -> false
    end;
fetch(?package_type_eqm, Id, #role{p_eqm = #package{items = Items}}) ->
    case lists:keyfind(Id, #item.id, Items) of
        Item = #item{id = Id} -> {ok, Item};
        false -> false
    end;
fetch(?package_type_pet, Id, #role{pet_bag = #package{items = Items}}) ->
    case lists:keyfind(Id, #item.id, Items) of
        Item = #item{id = Id} -> {ok, Item};
        false -> false
    end;
fetch(?package_type_home, Id, #role{p_home = #package{items = Items}}) ->
    case lists:keyfind(Id, #item.id, Items) of
        Item = #item{id = Id} -> {ok, Item};
        false -> false
    end;
fetch(_, _, _) -> false.

%% @doc 查找物品, 唯一键值的物品
-spec find(Mode, integer(), #package{}) -> false | {ok, #item{}} when
    Mode :: by_id | by_type | by_pos.
find(by_id, Id, #package{items = Items}) ->
    case lists:keyfind(Id, #item.id, Items) of
        Item = #item{id = Id} -> {ok, Item};
        false -> false
    end;
find(by_pos, Pos, #package{items = Items}) ->
    case lists:keyfind(Pos, #item.pos, Items) of
        Item = #item{pos = Pos} -> {ok, Item};
        false -> false
    end.

%% @doc 统计物品，非唯一键值的物品
-spec count(Mode, integer(), #package{}) -> {[#item{}] | [], non_neg_integer()} when
    Mode ::by_base_id | by_type.
count(by_base_id, BaseId, #package{items = Items}) ->
    do_count(by_base_id, BaseId, Items);
count(by_type, Type, #package{items = Items}) ->
    do_count(by_type, Type, Items).

%% @doc 查找背包中绑定物品与非绑定物品
-spec find_bind_unbind(BaseId::non_neg_integer(), #package{}) -> {BindItems, UnBindItems, BindNum, UnBindNum} when
    BindItems :: [#item{}],
    UnBindItems :: [#item{}],
    BindNum :: non_neg_integer(),
    UnBindNum :: non_neg_integer().
find_bind_unbind(BaseId, #package{items = Items}) ->
    do_find_bind_unbind(Items, BaseId, [], [], 0, 0).
do_find_bind_unbind([], _BaseId, BindItems, UnBindItems, BindNum, UnBindNum) ->
    {BindItems, UnBindItems, BindNum, UnBindNum};
do_find_bind_unbind([Item = #item{bind = ?true, quantity = N, base_id = BaseId} | T], BaseId, BindItems, UnBindItems, BindNum, UnBindNum) ->
    do_find_bind_unbind(T, BaseId, [Item | BindItems], UnBindItems, BindNum + N, UnBindNum);
do_find_bind_unbind([Item = #item{quantity = N, base_id = BaseId} | T], BaseId, BindItems, UnBindItems, BindNum, UnBindNum) ->
    do_find_bind_unbind(T, BaseId, BindItems, [Item | UnBindItems], BindNum, UnBindNum + N);
do_find_bind_unbind([_ | T], BaseId, BindItems, UnBindItems, BindNum, UnBindNum) ->
    do_find_bind_unbind(T, BaseId, BindItems, UnBindItems, BindNum, UnBindNum).

%% @doc 更新某个物品在包裹中位置,限定于BASEID不改变的情况，就是物品本质不变，属性改变情况，产生更新消息
-spec fresh_item(#item{}, #item{}, #package{}, #role{}) -> {ok, #package{}, #item{}}.
fresh_item(OldItem, NewItem, Package = #package{type = ?package_type_eqm, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(update, Role, [{?package_type_eqm, NewItem}]),
    {ok, Package#package{items = NewItems}, NewItem};
fresh_item(OldItem, NewItem, Package = #package{type = ?package_type_pet, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(update, Role, [{?package_type_pet, NewItem}]),
    {ok, Package#package{items = NewItems}, NewItem};
fresh_item(OldItem, NewItem, Package = #package{type = PackType, free_cell = FreeCell, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(update, Role, [{PackType, NewItem}]),
    case NewItem#item.pos =:= OldItem#item.pos of
        true ->
            {ok, Package#package{items = NewItems}, NewItem};
        false ->
            NewFreeCell = lists:sort([OldItem#item.pos | (FreeCell -- [NewItem#item.pos])]),
            {ok, Package#package{items = NewItems, free_cell = NewFreeCell}, NewItem}
    end;
fresh_item(_, _, _, _) -> false.

%% @doc 更新装备并且不推送消息
fresh_eqm(OldItem, NewItem, Package = #package{type = ?package_type_eqm, items = Items}) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    {ok, Package#package{items = NewItems}}.

%% @doc 更换某个物品，跟fresh_item类似，但限定于BASEID改变的情况，就是物品本身改变，产生增删消息
-spec replace_item(#item{}, #item{}, #package{}, #role{}) -> {ok, #package{}, #item{}}.
replace_item(OldItem, NewItem, Pack = #package{type = ?package_type_eqm, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(del, Role, [{?package_type_eqm, OldItem}]),
    push_item_info(add, Role, [{?package_type_eqm, NewItem}]),
    {ok, Pack#package{items = NewItems}, NewItem};
replace_item(OldItem, NewItem, Pack = #package{type = ?package_type_pet, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(del, Role, [{?package_type_pet, OldItem}]),
    push_item_info(add, Role, [{?package_type_pet, NewItem}]),
    {ok, Pack#package{items = NewItems}, NewItem};
replace_item(OldItem, NewItem, Pack = #package{type = PackType, free_cell = FreeCell, items = Items}, Role) ->
    NewItems = lists:keyreplace(OldItem#item.id, #item.id, Items, NewItem),
    push_item_info(del, Role, [{PackType, OldItem}]),
    push_item_info(add, Role, [{PackType, NewItem}]),
    case NewItem#item.pos =:= OldItem#item.pos of
        true ->
            {ok, Pack#package{items = NewItems}, NewItem};
        false ->
            NewFreeCell = lists:sort([OldItem#item.pos | (FreeCell -- [NewItem#item.pos])]),
            {ok, Pack#package{items = NewItems, free_cell = NewFreeCell}, NewItem}
    end;
replace_item(_, _, _, _) -> false.

%% @doc 单物品推送通知
-spec push_item_info(Mode, Send, ItemList) -> ok when
    Mode :: add | del | update,
    Send :: #role{} | pid() | #link{},
    ItemList :: [{PackageType, #item{}}] | [{PackageType, [#item{}]}],
    PackageType :: ?package_type_bag | ?package_type_store | ?package_type_eqm.
push_item_info(Mode, #role{link = #link{conn_pid = ConnPid}}, ItemList) ->
    do_send_info(Mode, ConnPid, ItemList, []);
push_item_info(Mode, ConnPid, ItemList) when is_pid(ConnPid) ->
    do_send_info(Mode, ConnPid, ItemList, []);
push_item_info(Mode, #link{conn_pid = ConnPid}, ItemList) ->
    do_send_info(Mode, ConnPid, ItemList, []);
push_item_info(_Mode, _Send, _Info) ->
    ?ERR("错误的参数结构，无法推送物品更新通知[_Mode:~w, _Send:~w, _Info:~w", [_Mode, _Send, _Info]),
    ok.

%% @doc 损益推送通知
-spec push_gain(GainList, #role{}) -> ok when
    GainList :: [{Type, Add, Del, Update}],
    Type :: ?package_type_bag,
    Add :: [#item{}],
    Del :: [#item{}],
    Update :: [#item{}].
push_gain([], _Role) -> ok;
push_gain([{Type, Add, Del, Update} | T], Role) ->
    push_item_info(del, Role, [{Type, Del}]),
    push_item_info(add, Role, [{Type, Add}]),
    push_item_info(update, Role, [{Type, Update}]),
    push_gain(T, Role).

%% ------------------------------------------------
%% 推送物品相关类消息
%% ------------------------------------------------
do_send_info(_Mode, _ConnPid, [], []) -> skip;
do_send_info(add, ConnPid, [], SendList) ->
    sys_conn:pack_send(ConnPid, 10510, {lists:reverse([{PackageType, item_lib:to_cli_items3(Item)}|| {PackageType, Item}<-SendList])}),
    ok;
do_send_info(add, ConnPid, [{PackageType, Item = #item{}} | T], SendList) ->
    NewSendList = [{PackageType, Item} | SendList],
    do_send_info(add, ConnPid, T, NewSendList);
do_send_info(add, ConnPid, [{PackageType, Items} | T], SendList) when is_list(Items) ->
    NewItemInfo = [{PackageType, Item} || Item <- Items],
    do_send_info(add, ConnPid, T, NewItemInfo ++ SendList);

do_send_info(del, ConnPid, [], SendList) ->
    sys_conn:pack_send(ConnPid, 10511, {lists:reverse(SendList)}),
    ok;
do_send_info(del, ConnPid, [{PackageType, Item = #item{}} | T], SendList) ->
    NewSendList = [{PackageType, Item} | SendList],
    do_send_info(del, ConnPid, T, NewSendList);
do_send_info(del, ConnPid, [{PackageType, Items} | T], SendList) when is_list(Items) ->
    NewItemInfo = [{PackageType, Item} || Item <- Items],
    do_send_info(del, ConnPid, T, NewItemInfo ++ SendList);

do_send_info(update, ConnPid, [], SendList) ->
    sys_conn:pack_send(ConnPid, 10512, {[{PackageType, item_lib:to_cli_items3(Item)}|| {PackageType, Item}<-SendList]}),
    ok;
do_send_info(update, ConnPid, [{PackageType, Item = #item{}} | T], SendList) ->
    NewSendList = [{PackageType, Item} | SendList],
    do_send_info(update, ConnPid, T, NewSendList);
do_send_info(update, ConnPid, [{PackageType, Items} | T], SendList) when is_list(Items) ->
    NewItemInfo = [{PackageType, Item} || Item <- Items],
    do_send_info(update, ConnPid, T, NewItemInfo ++ SendList).

check_pos(#package{volume = Volume1}, Pos1, #package{volume = Volume2}, Pos2) ->
    Pos1 >= 1 andalso Pos1 =< Volume1 andalso Pos2 >= 1 andalso Pos2 =< Volume2.
%% ------------------------------------------------
%% 统计
%% ------------------------------------------------
do_count(Mode, Key, Items) ->
    do_count(Mode, Key, Items, [], 0).

do_count(_, _, [], Result, Num) -> {Result, Num};
do_count(by_base_id, BaseId, [Item = #item{base_id = BaseId, quantity = Quantity} | T], Result, Num) ->
    do_count(by_base_id, BaseId, T, [Item | Result], Num + Quantity);
do_count(by_type, Type, [Item = #item{type = Type, quantity = Quantity} | T], Result, Num) ->
    do_count(by_type, Type, T, [Item | Result], Num + Quantity);
do_count(Mode, Key, [_ | T], Result, Num) ->
    do_count(Mode, Key, T, Result, Num).

%% ------------------------------------------------
%% 添加删除
%% ------------------------------------------------

do_add_no_push_items(Package, [], AddItems) -> {ok, Package, AddItems};
do_add_no_push_items(Package, [H | T], AddItems) ->
    case do_add(Package, H, AddItems) of
        full -> full;
        false -> false;
        {ok, NewPackage, NewAddItems} ->
            do_add_no_push_items(NewPackage, T, NewAddItems)
    end.

%% @doc 增加BASEID物品，但是不带通知
do_add_no_push_base_id(Package, [], Items) ->
    do_add_no_push_items(Package, Items, []);
do_add_no_push_base_id(Package, [{BaseId, Bind, Num} | T], Items) ->
    case item:make(BaseId, Bind, Num) of
        false ->
            ?ERR("生成物品失败: ~w", [{BaseId, Bind, Num}]),
            false;
        {ok, NewItems} ->
            do_add_no_push_base_id(Package, T, NewItems ++ Items)
    end;
do_add_no_push_base_id(Package, [NewItems = #item{} | T], Items) ->
    do_add_no_push_base_id(Package, T, [NewItems | Items]);
do_add_no_push_base_id(Package, [H = #item_make_args{} | T], Items) ->
    case item:make(H) of
        false ->
            ?ERR("生成物品失败: ~w", [H]),
            false;
        {ok, NewItems} ->
            do_add_no_push_base_id(Package, T, NewItems ++ Items)
    end;
do_add_no_push_base_id(_Package, [_H | _T], _Items) ->
    ?ERR("增加物品参数错误:~w", [_H]),
    false.

%% @doc 增加物品
%% do_add(Package = #package{type = ?package_type_eqm, items = Items}, Item = #item{id = Id}, BackItems) ->
%%     case lists:keyfind(Id, #item.id, Items) of
%%         false ->
%%             {ok, Package#package{items = [Item | Items]}, [Item | BackItems]};
%%         _ ->
%%             ?ERR("身上已有同ID装备，无法再次加入 ID:~w",[Id]),
%%             false
%%     end;
do_add(#package{free_cell = []}, _Item, _BackItems) -> full;
do_add(Package = #package{next_id = NextId, free_cell = [Pos | FreeCell], items = Items}, Item = #item{id = OldId}, BackItems) ->
    case OldId > 0 of
        true ->  %% 老ID若大于0，则不变
            NewI = Item#item{pos = Pos},
            {ok, Package#package{free_cell = FreeCell, items = [NewI | Items]}, [NewI | BackItems]};
        _ ->
            NewI = Item#item{id = NextId, pos = Pos},
            {ok, Package#package{next_id = NextId + 1, free_cell = FreeCell, items = [NewI | Items]}, [NewI | BackItems]}
    end.

%% @doc 按照ID删除物品
%% %% 删除装备栏的比较特殊，要特殊处理
%% del_by_id(Package = #package{type = ?package_type_eqm}, ItemInfo) ->
%%     do_del_eqm(Package, ItemInfo, []);
del_by_id(Package, ItemInfo) ->
    do_del_by_id(Package, ItemInfo, [], []).
do_del_by_id(Package, [], DelList, FreshList) ->
    {ok, Package, DelList, FreshList};
do_del_by_id(Package, [{ItemId, Num} | T], DelList, FreshList) ->
    case do_del_by_id(Package, ItemId, Num, DelList, FreshList) of
        {false, Reason} -> {false, Reason, {ItemId, Num}};
        {ok, NewPackage, NewDelList, NewFreshList} ->
            do_del_by_id(NewPackage, T, NewDelList, NewFreshList)
    end.

do_del_by_id(Package = #package{free_cell = FreeCell, items = Items}, ItemId, Num, DelList, FreshList)
when Num > 0 ->
    SortItem = lists:sort(fun sort_item_by_bind/2, Items),
    case do_del_by_id(SortItem, [], ItemId, [], Num, DelList, FreshList) of
        {false, Reason} -> {false, Reason};
        {ok, NewItems, NewFreeCell, NewDelList, NewFreshList} ->
            F = lists:sort(NewFreeCell ++ FreeCell),
            {ok, Package#package{free_cell = F, items = NewItems}, NewDelList, NewFreshList}
    end;
do_del_by_id(_Package, _, _, _, _) -> {false, ?T("无法扣除0个物品")}.

do_del_by_id([], _Items, _ItemId, _NewFreeCell, _Num, _DelList, _FreshList) -> {false, ?T("未发现物品")};
do_del_by_id([Item = #item{id = Fid, quantity = Q, pos = Pos} | T], Items, Fid, NewFreeCell, Num, DelList, FreshList) ->
    N = Q - Num,
    if
        N =:= 0 ->
            {ok, T ++ Items, [Pos | NewFreeCell], [Item | DelList], FreshList};
        N > 0 ->
            {ok, [Item#item{quantity = N} | T] ++ Items, NewFreeCell, DelList, [Item#item{quantity = N} | FreshList]};
        true ->
            {false, ?T("数量不足，无法扣除")}
    end;
do_del_by_id([Item | T], Items, Id, NewFreeCell, Num, DelList, FreshList) ->
    do_del_by_id(T, [Item|Items], Id, NewFreeCell, Num, DelList, FreshList).

%% %% @doc 执行删除身上装备
%% do_del_eqm(Package, [], DelList) -> {ok, Package, DelList, []};
%% do_del_eqm(Package, [{ItemId, 1} | T], DelList) ->
%%     case do_del_eqm(Package, ItemId, 1, DelList) of
%%         {false, Reason} -> {false, Reason};
%%         {ok, NewPackage, NewDelList} ->
%%             do_del_eqm(NewPackage, T, NewDelList)
%%     end;
%% do_del_eqm(_Package, [{_ItemId, _Num} | _T], _DelList) ->
%%     {false, ?T("数量不正确, 扣除失败")}.
%% 
%% do_del_eqm(Package = #package{items = Items}, ItemId, _Num, DelList) ->
%%     case lists:keyfind(ItemId, #item.id, Items) of
%%         OffItem = #item{id = ItemId} ->
%%             {ok, Package#package{items = lists:keydelete(ItemId, #item.id, Items)}, [OffItem | DelList]};
%%         _ ->
%%             {false, ?T("未发现该装备")}
%%     end.

%% @doc 按照BASEID删除对应全部物品,无视BIND与非BIND
del_all_by_base_id(Package, ItemInfo) ->
    do_del_all_by_base_id(Package, ItemInfo, []).
do_del_all_by_base_id(Package = #package{free_cell = FreeCell}, [], DelList) ->
    NewFreeCell = lists:sort(FreeCell),
    {ok, Package#package{free_cell = NewFreeCell}, DelList};
do_del_all_by_base_id(Package = #package{free_cell = FreeCell, items = Items}, [BaseId | T], DelList) ->
    Fun = fun(I = #item{base_id = IB, pos = Pos}, {ItemL, DelL, FreeL}) ->
            case IB of
                BaseId ->
                    {ItemL, [I | DelL], [Pos | FreeL]};
                _ ->
                    {[I | ItemL], DelL, FreeL}
            end
    end,
    {NewItems, NewDelList, NewFreeCell} = lists:foldl(Fun, {[], DelList, FreeCell}, Items),
    do_del_all_by_base_id(Package#package{free_cell = NewFreeCell, items = NewItems}, T, NewDelList).

%% @doc 按照BASEID删除物品，无视BIND与非BIND
del_by_base_id(Package, ItemInfo) ->
    do_del_by_base_id(Package, ItemInfo, [], []).
do_del_by_base_id(Package, [], DelList, FreshList) -> {ok, Package, DelList, FreshList};
do_del_by_base_id(Package, [{BaseId, Num} | T], DelList, FreshList) ->
    case do_del_by_base_id(Package, BaseId, Num, DelList, FreshList) of
        {false, Reason} -> {false, Reason, {BaseId, Num}};
        {ok, NewPackage, NewDelList, NewFreshList} ->
            do_del_by_base_id(NewPackage, T, NewDelList, NewFreshList)
    end.

do_del_by_base_id(Package = #package{free_cell = FreeCell, items = Items}, BaseId, Num, DelList, FreshList) when Num > 0 ->
    SortItem = lists:sort(fun sort_item_by_bind/2, Items),
    case do_del_by_base_id(SortItem, [], BaseId, [], Num, DelList, FreshList) of
        {false, Reason} -> {false, Reason};
        {ok, NewItems, NewFreeCell, NewDelList, NewFreshList} ->
            F = lists:sort(NewFreeCell ++ FreeCell),
            {ok, Package#package{free_cell = F, items = NewItems}, NewDelList, NewFreshList}
    end;
do_del_by_base_id(_Package, _, _, _, _) -> {false, ?T("无法扣除0个物品")}.

do_del_by_base_id([], _Items, BaseId, _NewFreeCell, Num, _DelList, _FreshList) when Num > 0 ->
    {false, util:fbin(?T("物品[~ts]不足"), [item:attr(name, BaseId)])};
do_del_by_base_id([Item = #item{base_id = BaseId, quantity = Q, pos = Pos} | T], Items, BaseId, NewFreeCell, Num, DelList, FreshList) ->
    N = Q - Num,
    if
        N =:= 0 ->
            {ok, T ++ Items, [Pos | NewFreeCell], [Item | DelList], FreshList};
        N > 0 ->
            {ok, [Item#item{quantity = N} | T] ++ Items, NewFreeCell, DelList, [Item#item{quantity = N} | FreshList]};
        true ->
            do_del_by_base_id(T, Items, BaseId, [Pos | NewFreeCell], Num - Q, [Item | DelList], FreshList)
    end;
do_del_by_base_id([Item | T], Items, BaseId, NewFreeCell, Num, DelList, FreshList) ->
    do_del_by_base_id(T, [Item | Items], BaseId, NewFreeCell, Num, DelList, FreshList).

%%sort_pos(#item{pos = Pos1}, #item{pos = Pos2}) when Pos1 < Pos2 -> true;
%%sort_pos(_, _) -> false.

sort_quantity(#item{quantity = Q1}, #item{quantity = Q2}) when Q1 < Q2 -> true;
sort_quantity(_, _) -> false.

%% 排序
sort_item_by_bind(#item{bind = Bind1}, #item{bind = Bind2}) when Bind1 > Bind2 -> true;
sort_item_by_bind(Item1 = #item{bind = Bind}, Item2 = #item{bind = Bind}) ->
    sort_quantity(Item1, Item2);
sort_item_by_bind(_, _) -> false.

%% @doc 存储空间扩容
add_volume(Role = #role{p_eqm = #package{open_times = OpenTimes}}, ?package_type_eqm) ->
    NewOpenTimes = OpenTimes + 1,
    CostL = package_data:get({?package_type_eqm, NewOpenTimes}),
    Loss = format:val_to_loss(CostL, make_package),
    case Loss of
        [_ | _] ->
            case role_gain:do(Role, Loss) of
                {ok, LossRole = #role{p_eqm = PEqm = #package{volume = Volume, free_cell = FreeCell}}} ->
                    log:log_gain(Loss, Role, LossRole, ?log_package, util:fbin("存储空间扩容, 次数:~w", [NewOpenTimes])),
                    NewVolume = Volume + ?package_eqm_vol_unit,
                    NewPEqm = PEqm#package{volume = NewVolume, free_cell = FreeCell ++ ?free_cell(Volume + 1, NewVolume), open_times = NewOpenTimes},
                    NewRole = LossRole#role{p_eqm = NewPEqm},
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]装备背包扩容[Times:~w]失败：~w", [Role#role.name, OpenTimes, Err]),
                    {false, ?T("钻石不足，扩容失败")}
            end;
        _ -> {false, ?T("无法消耗钻石，扩容失败")}
    end;
add_volume(_Role, _Type) ->
    {false, ?T("无法扩容未知的存储空间")}.

%% @doc 推送存储空间容量信息
push_package_volume(Role = #role{p_eqm = #package{volume = Volume, open_times = OpenTimes}}, Type = ?package_type_eqm) ->
    role:pack_send(Role, 10526, {Type, Volume + month_card:package_vol(Role), OpenTimes}),
    ok;
push_package_volume(Role = #role{pet_bag = #package{volume = Volume, open_times = OpenTimes}}, Type = ?package_type_pet) ->
    role:pack_send(Role, 10526, {Type, Volume, OpenTimes}),
    ok;
push_package_volume(Role, Type) ->
    ?ERR("[~ts]无法推送存储空间容量信息:~w", [Role#role.name, Type]),
    ok.
