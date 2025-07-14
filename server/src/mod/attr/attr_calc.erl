%%----------------------------------------------------
%% 属性计算处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(attr_calc).
-export([ 
       do/2
       ,do/3
       ,ratio/2
       ,base_ratio/2
       ,apply_attr_in_combat/2
       ,calc_by_base_attr/2
       ,change_attr/2
       ,calc_power/1
       ,fight_object_add_attr/2
       ,sum_attr/1
       ,avg_attr/1
       ,attr_per2name/1
    ]).
-include("common.hrl").
-include("role.hrl").
-include("attr.hrl").
-include("combat.hrl").
-define(attr_calc_list, [
        %% career_attr, buff, title
    ]).

%% 属性计算处理
-spec do(#role{}, #attr_calc{}) -> #attr_calc{}.
do(Role, AC) ->
    do(?attr_calc_list, Role, AC).

do([], _Role, AC) ->
    AC;
do([Label | T], Role, AC) ->
    NewAC = do(Label, Role, AC),
    do(T, Role, NewAC);
do(_Label, _Role, AC) ->
    ?ERR("未处理属性计算类型：~w", [_Label]),
    AC.

%% @doc 属性放大
-spec ratio(non_neg_integer(), #attr{}) -> #attr{}.
ratio(Ratio, Attr) ->
    attr_data:attr_ratio({Ratio, Attr}).

%% @doc 基础属性放大（只对攻防血加成）
-spec base_ratio(non_neg_integer(), #attr{}) -> #attr{}.
base_ratio(Ratio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * Ratio / 1000),
        def_p                    = util:round(Attr#attr.def_p                * Ratio / 1000),
        def_s                    = util:round(Attr#attr.def_s                * Ratio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * Ratio / 1000),
        def                      = util:round(Attr#attr.def                  * Ratio / 1000)
    }.

-spec apply_attr_in_combat(BaseAttr::#attr{}, Additions::list()) -> #attr{}.
apply_attr_in_combat(BaseAttr, []) ->
    BaseAttr;
apply_attr_in_combat(BaseAttr, Additions) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Additions, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    Attr2 = attr_data:mix_attr_and_attr(BaseAttr, Attr1),
    attr_data:mix_attr_and_attr(Attr2, AttrAdd).

%% 根据基本属性计算
-spec calc_by_base_attr(BaseAttr::#attr{}, Additions::list()) -> #attr{}.
calc_by_base_attr(_BaseAttr, []) ->
    #attr{};
calc_by_base_attr(BaseAttr, Additions) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Additions, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    attr_data:mix_attr_and_attr(Attr1, AttrAdd).

%% @doc 改变防御，气血，攻击 x Param
change_attr(Attr, Param) ->Attr#attr{
    atk                      = util:uround(Attr#attr.atk                       * Param),
    def_p                    = util:uround(Attr#attr.def_p                     * Param),
    def_s                    = util:uround(Attr#attr.def_s                     * Param),
    hp_max                   = max(util:uround(Attr#attr.hp_max                    * Param), 1),
    def                      = util:uround(Attr#attr.def                       * Param)
    }.

%% @doc 计算战力
calc_power(AttrList) ->
    Power = lists:sum([attr_data:attr_atom2power(Key) * V || {Key, V} <- AttrList]),
    Power div 1000.

%% @doc 战斗角色增加属性
-spec fight_object_add_attr(#fight_object{} | list(), list()) -> #fight_object{}.
fight_object_add_attr(F, []) ->
    F;
fight_object_add_attr(F = #fight_object{init_attr = InitAttr, base_attr = BaseAttr}, AddAttr) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(AddAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(InitAttr, Ratio),
    Attr2 = attr_data:mix_attr_and_attr(AttrAdd, Attr1),
    NewBaseAttr = #attr{hp_max = HpMax} = attr_data:mix_attr_and_attr(BaseAttr, Attr2),
    F#fight_object{base_attr = NewBaseAttr, fight_attr = NewBaseAttr, hp = HpMax, hp_max = HpMax};
fight_object_add_attr(FOL, AddAttr) ->
    [fight_object_add_attr(F, AddAttr) || F <- FOL].

%% @doc 属性和计算
-spec sum_attr([#attr{}]) -> #attr{}.
sum_attr([Attr]) -> Attr;
sum_attr([Attr1, Attr2 | L]) ->
    sum_attr([attr_data:mix_attr_and_attr(Attr1, Attr2) | L]).

%% @doc 属性平均值
-spec avg_attr([#attr{}]) -> #attr{}.
avg_attr([Attr]) -> Attr;
avg_attr(AttrL) ->
    SumAttr = sum_attr(AttrL),
    attr_data:attr_ratio({1000/length(AttrL), SumAttr}).

%% @doc 百分比属性名转换
attr_per2name(atk_per) -> atk;
attr_per2name(def_per) -> def;
attr_per2name(hp_max_per) -> hp_max;
attr_per2name(speed_per) -> speed;
attr_per2name(AttrName) -> AttrName.
