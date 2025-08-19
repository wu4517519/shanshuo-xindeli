%%----------------------------------------------------
%% 物品容器数据结构定义
%% @author shawn
%% @end
%%----------------------------------------------------
-ifndef(PACKAGE_H_).
-define(PACKAGE_H_, 1).

%% 包裹类型定义
-define(package_type_bag, 1).           %% 背包
-define(package_type_store, 2).         %% 仓库
-define(package_type_eqm, 3).           %% 装备
-define(package_type_home, 4).          %% 家园
-define(package_type_pet, 5).           %% 宠物道具

-define(free_cell(M, N), lists:seq(M, N)).

%% 存储空间初始容量
-define(package_bag_size, package_data:get_const(bag_vol_def)).
-define(package_store_size, 25).
-define(package_eqm_size, package_data:get_const(partner_eqm_vol_def)).

%% 存储空间最大容量
-define(package_bag_max_size, package_data:get_const(bag_vol_max)).
-define(package_store_max_size, 50).
-define(package_eqm_max_size, package_data:get_const(eqm_bag_vol_max)).

-define(package_eqm_vol_unit, package_data:get_const(eqm_bag_vol_open_def)).

-define(package_bag_base_line, 66).

%% 包裹数据结构
-record(package, {
        %% 包裹类型
        type = ?package_type_bag    :: integer()
        %% 下一个ID
        ,next_id = 1                :: pos_integer()
        %% 包裹容量
        ,volume = 0                 :: non_neg_integer()
        %% 包裹扩容次数
        ,open_times = 0            :: non_neg_integer()
        %% 空余格子编号
        ,free_cell = []             :: list()
        %% 物品数据
        ,items = []                 :: [tuple()]
    }
).

-endif.
