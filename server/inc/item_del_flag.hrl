%% @author zhaohongxue
%% 物品添加/删除标记, 宏定义  item:make/3  storage:del接口 的Flag 参数
%% /item_flag/make_item_flag.php  生成 item_flag.xml 
%% -define(default_del_flag, 0). %% 初始化方式，一般不允许传递
%% 定义其他方式的删除物品 
-define(default_del_iflag, 0). %% 默认删除 
